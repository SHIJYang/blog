import { and, eq, ne, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { memoryNote } from '../../db/schema'
import { cached } from '../../cache'
import type { AuthUser } from '../../http/auth'
import { chat } from '../ai/client'
import { NOTE_STATUS, PRIVACY_SEALED } from './common'

const SHANGHAI_OFFSET = 8 * 3600 * 1000

/** 上海时区某天 0 点的瞬时（minusDays 为负数表示往前推） */
function shanghaiDayStart(base: Date, offsetDays: number) {
  const shifted = new Date(base.getTime() + SHANGHAI_OFFSET)
  const midnight = Date.UTC(
    shifted.getUTCFullYear(),
    shifted.getUTCMonth(),
    shifted.getUTCDate() + offsetDays,
  )
  return new Date(midnight - SHANGHAI_OFFSET)
}

function shanghaiDateLabel(date: Date) {
  const shifted = new Date(date.getTime() + SHANGHAI_OFFSET)
  const month = String(shifted.getUTCMonth() + 1).padStart(2, '0')
  const day = String(shifted.getUTCDate()).padStart(2, '0')
  return `${month}-${day}`
}

/** drizzle 对 raw sql 字段可能返回 Date 或 pg 文本时间串，这里统一转毫秒 */
function toTimeMs(value: unknown): number {
  if (value instanceof Date) return value.getTime()
  if (typeof value === 'number') return value
  if (typeof value === 'string') {
    let s = value.trim()
    if (!s) return 0
    s = s.replace(' ', 'T')
    // pg 文本时间可能是 "+00"（缺分钟），补全成 "+00:00"；完全无时区则按 UTC 解释
    if (/[+-]\d{2}$/.test(s)) s = `${s}:00`
    else if (!/(?:Z|[+-]\d{2}:?\d{2})$/.test(s)) s = `${s}Z`
    const parsed = Date.parse(s)
    return Number.isNaN(parsed) ? 0 : parsed
  }
  return 0
}

type Segment = {
  start: string
  end: string
  memoryCount: number
  emotions: Array<{ emotion: string; count: number }>
  titles: string[]
}

/**
 * 阶段性状态聚合：最近 N 天按 4 段统计记忆与情绪，AI 生成一句阶段状态描述。
 * 结果按「用户 + 窗口起始日」缓存 6 小时，避免首页每次刷新都调 AI。
 */
export async function phaseState(user: AuthUser, daysInput?: number) {
  const days = Math.min(90, Math.max(7, Number(daysInput) || 30))
  const now = new Date()
  const windowStart = shanghaiDayStart(now, -(days - 1))
  const cacheKey = `phase:${user.id}:${windowStart.toISOString()}:${days}`

  return cached(cacheKey, 6 * 3600, () => buildPhaseState(user, days, now))
}

async function buildPhaseState(user: AuthUser, days: number, now: Date) {
  const db = getDb()
  const windowStart = shanghaiDayStart(now, -(days - 1))
  const timeExpr = sql`coalesce(${memoryNote.finishTime}, ${memoryNote.createTime})`

  const notes = await db
    .select({
      id: memoryNote.id,
      title: memoryNote.autoTitle,
      emotions: memoryNote.emotions,
      diary: memoryNote.finalDiary,
      time: sql<Date>`${timeExpr}`,
    })
    .from(memoryNote)
    .where(
      and(
        eq(memoryNote.userId, user.id),
        eq(memoryNote.isDeleted, 0),
        ne(memoryNote.privacy, PRIVACY_SEALED),
        ne(memoryNote.status, NOTE_STATUS.ABANDONED),
        sql`${timeExpr} >= ${windowStart.toISOString()}`,
      ),
    )
    .orderBy(timeExpr)

  if (notes.length < 3) {
    return {
      days,
      statement: '',
      source: 'empty' as const,
      generatedAt: now.toISOString(),
      segments: [] as Segment[],
    }
  }

  // 4 段边界（相对今天的天数）：29..22 / 22..15 / 15..8 / 8..明天
  const span = Math.max(1, Math.floor((days - 1) / 3))
  const boundaries = [days - 1, days - 1 - span, days - 1 - span * 2, days - 1 - span * 3, 0]
  const segments: Segment[] = []
  for (let index = 0; index < 4; index += 1) {
    const from = shanghaiDayStart(now, -boundaries[index])
    const to =
      index === 3 ? shanghaiDayStart(now, 1) : shanghaiDayStart(now, -boundaries[index + 1])
    const items = notes.filter((note) => {
      const time = toTimeMs(note.time)
      return time >= from.getTime() && time < to.getTime()
    })
    const counter = new Map<string, number>()
    for (const item of items) {
      for (const tag of item.emotions ?? []) {
        const value = tag.trim()
        if (value) counter.set(value, (counter.get(value) ?? 0) + 1)
      }
    }
    segments.push({
      start: shanghaiDateLabel(from),
      end: shanghaiDateLabel(new Date(to.getTime() - 1)),
      memoryCount: items.length,
      emotions: [...counter.entries()]
        .sort((a, b) => b[1] - a[1])
        .slice(0, 3)
        .map(([emotion, count]) => ({ emotion, count })),
      titles: items
        .map((item) => (item.title ?? '').trim())
        .filter(Boolean)
        .slice(0, 3),
    })
  }

  const fallback = buildFallbackStatement(segments, notes.length)
  const summary = segments
    .map(
      (segment, index) =>
        `第${index + 1}段 ${segment.start}~${segment.end}：记录 ${segment.memoryCount} 条` +
        (segment.emotions.length > 0
          ? `，情绪 ${segment.emotions.map((item) => item.emotion).join('、')}`
          : '') +
        (segment.titles.length > 0 ? `，片段「${segment.titles.join('」「')}」` : ''),
    )
    .join('\n')

  let statement = fallback
  let source: 'ai' | 'fallback' = 'fallback'
  try {
    const reply = await chat(
      '你是「拾光」，用户专属的私人时光收纳者。温柔、安静、不说教、不鸡汤、不总结人生。' +
        '请根据最近一段时间的记录，用一句不超过 80 字的话描述用户当前所处的「阶段性状态」，' +
        '语气像安静陪伴，不要罗列数字，不要追问，直接输出这句话。',
      [`最近 ${days} 天的记录分段如下：\n${summary}`],
      120,
      0.85,
    )
    const trimmed = (reply ?? '').trim()
    if (trimmed) {
      statement = trimmed
      source = 'ai'
    }
  } catch (error) {
    console.warn('[memory] 阶段状态生成失败，使用拼接文案:', (error as Error).message)
  }

  return {
    days,
    statement,
    source,
    generatedAt: now.toISOString(),
    segments,
  }
}

function buildFallbackStatement(segments: Segment[], total: number) {
  const emotionCounter = new Map<string, number>()
  for (const segment of segments) {
    for (const item of segment.emotions) {
      emotionCounter.set(item.emotion, (emotionCounter.get(item.emotion) ?? 0) + item.count)
    }
  }
  const top = [...emotionCounter.entries()].sort((a, b) => b[1] - a[1])[0]?.[0]
  const active = segments.reduce((best, item) => (item.memoryCount > best.memoryCount ? item : best), segments[0])
  const base = `最近这段时间你留下了 ${total} 段记录`
  const withEmotion = top ? `${base}，最常出现的是「${top}」` : base
  return active && active.memoryCount > 0
    ? `${withEmotion}；${active.start}~${active.end} 记得最多，有 ${active.memoryCount} 条。`
    : `${withEmotion}。`
}
