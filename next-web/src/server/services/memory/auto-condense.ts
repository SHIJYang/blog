import { and, eq, inArray, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { memoryMessage, memoryNote } from '../../db/schema'
import type { AuthUser } from '../../http/auth'
import { NOTE_STATUS } from './common'
import { condenseMemory } from './core'

/**
 * 对话冷场自动浓缩（对应旧后端 MemoryAutoCondenseService 的定时任务）。
 * Next.js 没有常驻调度器，这里改为「请求触发的惰性扫描」：全局 60 秒最多扫一次，
 * 单轮最多浓缩 5 条，避免把 AI 打爆。
 */
const IDLE_MINUTES = Number(process.env.MEMORY_AUTO_CONDENSE_IDLE_MINUTES ?? 2)
const MAX_PER_ROUND = Number(process.env.MEMORY_AUTO_CONDENSE_MAX_PER_ROUND ?? 5)
const SWEEP_INTERVAL_MS = 60_000

let lastSweepAt = 0
let sweeping = false

export function scheduleAutoCondense() {
  const now = Date.now()
  if (sweeping || now - lastSweepAt < SWEEP_INTERVAL_MS) return
  lastSweepAt = now
  sweeping = true
  void sweep()
    .catch((error) => console.warn('[memory] 自动浓缩扫描异常:', (error as Error).message))
    .finally(() => {
      sweeping = false
    })
}

async function sweep() {
  const db = getDb()
  const chatting = await db
    .select()
    .from(memoryNote)
    .where(and(eq(memoryNote.status, NOTE_STATUS.CHATTING), eq(memoryNote.isDeleted, 0)))
  if (chatting.length === 0) return

  const ids = chatting.map((note) => note.id)
  const latest = await db
    .select({
      memoryId: memoryMessage.memoryId,
      latestTime: sql<Date>`MAX(${memoryMessage.createTime})`,
    })
    .from(memoryMessage)
    .where(and(inArray(memoryMessage.memoryId, ids), eq(memoryMessage.isDeleted, 0)))
    .groupBy(memoryMessage.memoryId)
  const latestMap = new Map(
    latest.map((row) => [row.memoryId, new Date(row.latestTime as unknown as string).getTime()]),
  )

  const now = Date.now()
  let condensed = 0

  for (const note of chatting) {
    if (condensed >= MAX_PER_ROUND) break
    const last = latestMap.get(note.id)
    if (!last) continue
    if (now - last < IDLE_MINUTES * 60_000) continue

    const syntheticUser: AuthUser = {
      id: note.userId,
      username: '',
      nickname: '',
      email: '',
      avatar: null,
      role: 'USER',
    }

    try {
      await condenseMemory(syntheticUser, note.id, null, new Request('http://internal.local/api/memory'))
      condensed += 1
    } catch (error) {
      // 单条失败不影响其它（可能封存未解锁、或 AI 失败）
      console.warn('[memory] 自动浓缩跳过:', note.id, (error as Error).message)
    }
  }
}
