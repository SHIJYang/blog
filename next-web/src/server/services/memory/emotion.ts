import { and, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { memoryEmotion, memoryNote } from '../../db/schema'
import { splitEmotions } from './common'
import { chat } from '../ai/client'
import { isAgentSkillEnabled } from '../ai/settings'
import { resolveSkillPrompt } from '../ai/skills'

/**
 * 情绪锚点记忆（对应旧后端 MemoryEmotionService）。
 * AI 自由生成情绪标签 → 落 memory_message.emotion → 聚合进 memory_note.emotions；
 * 归并表 memory_emotion 只维护「规范名 + 别名集合」，出现次数实时聚合。
 */
const CANONICAL = ['松弛', '治愈', '疲惫', '开心', '平淡', '想念', '充实']

export function mapToCanonical(tag: string): string {
  if (!tag) return tag
  for (const canonical of CANONICAL) {
    if (canonical === tag || tag.includes(canonical) || canonical.includes(tag)) return canonical
  }
  return tag
}

/** 从一段文字中提取 1-3 个情绪标签；失败返回 null，不阻断主流程 */
export async function extractEmotions(text: string | null | undefined): Promise<string | null> {
  if (!text || !text.trim()) return null
  if (!(await isAgentSkillEnabled('shiguang.emotion_extract'))) return null
  try {
    const systemPrompt = await resolveSkillPrompt(
      'shiguang.emotion_extract',
      '你是敏锐温柔的情绪感知器，只如实捕捉文字里的真实情绪。',
      { applyPersona: false },
    )
    const raw = await chat(
      systemPrompt,
      [
        `从这段文字中提取用户的情绪/心境，用 1-3 个中文双字词表述（如实、克制，不要鸡汤化）。直接输出用逗号分隔的词，不要解释，不要标点符号。\n文字：${text}`,
      ],
      60,
      0.5,
    )
    if (!raw.trim()) return null

    const cleaned = raw.replace(/[[\]"“”'‘’()（）]/g, '').trim()
    const tags: string[] = []
    for (const part of cleaned.split(/[，,、\s]+/)) {
      const tag = part.trim()
      if (tag.length >= 2 && tag.length <= 6 && !tags.includes(tag)) tags.push(tag)
      if (tags.length >= 3) break
    }
    return tags.length ? tags.join(',') : null
  } catch (error) {
    console.warn('[memory] 情绪提取失败，忽略:', (error as Error).message)
    return null
  }
}

/** 把一组情绪标签合并进记忆的情绪聚合字段（去重、最多保留 12 个） */
export async function mergeIntoNote(memoryId: number, emotions: string | null | undefined) {
  if (!emotions?.trim()) return
  const db = getDb()
  const [note] = await db
    .select({ emotions: memoryNote.emotions })
    .from(memoryNote)
    .where(eq(memoryNote.id, memoryId))
    .limit(1)
  if (!note) return

  const merged = new Set<string>(note.emotions ?? [])
  for (const tag of splitEmotions(emotions)) merged.add(tag)

  let values = [...merged]
  if (values.length > 12) values = values.slice(values.length - 12)

  await db
    .update(memoryNote)
    .set({ emotions: values, updateTime: new Date() })
    .where(eq(memoryNote.id, memoryId))
}

/** 把用户的自由情绪标签归并进规范桶（memory_emotion） */
export async function mergeEmotions(userId: number) {
  const db = getDb()
  const notes = await db
    .select({ emotions: memoryNote.emotions })
    .from(memoryNote)
    .where(eq(memoryNote.userId, userId))

  const tags = new Set<string>()
  for (const note of notes) {
    for (const tag of note.emotions ?? []) {
      if (tag.trim()) tags.add(tag.trim())
    }
  }
  if (tags.size === 0) return

  const aliasMap = new Map<string, string[]>()
  for (const tag of tags) {
    const bucket = mapToCanonical(tag)
    const list = aliasMap.get(bucket) ?? []
    list.push(tag)
    aliasMap.set(bucket, list)
  }

  for (const [bucket, aliases] of aliasMap) {
    const [existing] = await db
      .select()
      .from(memoryEmotion)
      .where(and(eq(memoryEmotion.userId, userId), eq(memoryEmotion.emotion, bucket)))
      .limit(1)

    if (!existing) {
      await db.insert(memoryEmotion).values({
        userId,
        emotion: bucket,
        aliases: [...new Set(aliases)],
        lastSeenAt: new Date(),
      })
      continue
    }

    const merged = new Set<string>(existing.aliases ?? [])
    for (const alias of aliases) merged.add(alias)
    let values = [...merged]
    if (values.length > 20) values = values.slice(values.length - 20)

    await db
      .update(memoryEmotion)
      .set({ aliases: values, lastSeenAt: new Date() })
      .where(eq(memoryEmotion.id, existing.id))
  }
}
