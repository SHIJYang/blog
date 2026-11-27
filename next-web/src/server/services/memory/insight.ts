import { and, asc, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { memoryInsight, type MemoryInsightRow } from '../../db/schema'
import { AppError } from '../../http/result'
import { chat, embed, normalizeVector } from '../ai/client'
import { INSIGHT_SOURCE } from './common'

/**
 * 记忆闪光点（对应旧后端 MemoryInsightService）。
 * 凝聚后 AI 提炼 1-5 条，用户也可手动增删；每条独立向量化。
 */
const SYSTEM_PROMPT = '你是拾光碎念的闪光点提炼器，只提炼真实、具体、值得被记住的瞬间，不编造、不空泛。'

function cleanLine(line: string) {
  return line
    .trim()
    .replace(/^[-•*\d.、\s]+/, '')
    .replace(/^["“”']|["“”']$/g, '')
    .trim()
}

export async function extractInsights(
  diary: string | null | undefined,
  memories: string | null | undefined,
): Promise<string[]> {
  if (!diary?.trim() && !memories?.trim()) return []

  const context = memories?.trim() ? `${memories}\n${diary ?? ''}` : (diary ?? '')
  try {
    const prompt = `下面是一段私人记忆。请提炼出其中最值得被记住的「闪光点」：具体的事、真实的情绪、有画面感的瞬间、自己在意的小细节。
要求：
- 每条只保留一个独立、具体、有信息量的点，不要流水账、不要复述全文、不要空泛的感慨。
- 用第一人称「我」，语气自然像自己会记住的那句话。
- 最多 5 条，每条不超过 40 字；如果没有值得记住的，输出空。
- 每条独立成一行，不要编号。

记忆内容：
${context}`
    const raw = await chat(SYSTEM_PROMPT, [prompt], 500, 0.5)
    if (!raw.trim()) return []

    const lines: string[] = []
    for (const line of raw.split('\n')) {
      const cleaned = cleanLine(line)
      if (cleaned && !lines.includes(cleaned)) lines.push(cleaned)
      if (lines.length >= 5) break
    }
    return lines
  } catch (error) {
    console.warn('[memory] 闪光点提炼失败:', (error as Error).message)
    return []
  }
}

async function embedOrNull(text: string): Promise<number[] | null> {
  try {
    const vector = await embed(text)
    return vector && vector.length > 0 ? normalizeVector(vector) : null
  } catch (error) {
    console.warn('[memory] 闪光点向量化失败:', (error as Error).message)
    return null
  }
}

/** 用户手动添加一条闪光点 */
export async function addInsight(userId: number, memoryId: number, content: string) {
  if (!content?.trim()) throw new AppError(400, '闪光点内容不能为空')
  const text = content.trim().slice(0, 200)
  const embedding = await embedOrNull(text)

  const db = getDb()
  const [row] = await db
    .insert(memoryInsight)
    .values({
      userId,
      memoryId,
      content: text,
      source: INSIGHT_SOURCE.USER,
      embedding,
    })
    .returning()
  return row
}

/** 删除一条闪光点（软删） */
export async function deleteInsight(userId: number, insightId: number, admin: boolean) {
  const db = getDb()
  const [insight] = await db
    .select()
    .from(memoryInsight)
    .where(and(eq(memoryInsight.id, insightId), eq(memoryInsight.isDeleted, 0)))
    .limit(1)
  if (!insight) throw new AppError(404, '闪光点不存在')
  if (!admin && insight.userId !== userId) {
    throw new AppError(403, '无权删除他人的闪光点')
  }

  await db
    .update(memoryInsight)
    .set({ isDeleted: 1 })
    .where(eq(memoryInsight.id, insightId))
}

/** 为一条记忆生成闪光点：只清掉 AI 自动生成的旧条目，保留用户手动的 */
export async function generateForMemory(
  userId: number,
  memoryId: number,
  title: string,
  diary: string,
  conversation: string,
): Promise<MemoryInsightRow[]> {
  const db = getDb()
  await db
    .update(memoryInsight)
    .set({ isDeleted: 1 })
    .where(
      and(
        eq(memoryInsight.userId, userId),
        eq(memoryInsight.memoryId, memoryId),
        eq(memoryInsight.source, INSIGHT_SOURCE.AI),
        eq(memoryInsight.isDeleted, 0),
      ),
    )

  const points = await extractInsights(`${diary}\n${conversation}`, title)
  if (points.length === 0) return []

  const saved: MemoryInsightRow[] = []
  for (const point of points) {
    const embedding = await embedOrNull(point)
    const [row] = await db
      .insert(memoryInsight)
      .values({
        userId,
        memoryId,
        content: point.slice(0, 500),
        source: INSIGHT_SOURCE.AI,
        embedding,
      })
      .returning()
    if (row) saved.push(row)
  }
  return saved
}

export async function listByMemoryId(userId: number, memoryId: number) {
  const db = getDb()
  return db
    .select()
    .from(memoryInsight)
    .where(
      and(
        eq(memoryInsight.userId, userId),
        eq(memoryInsight.memoryId, memoryId),
        eq(memoryInsight.isDeleted, 0),
      ),
    )
    .orderBy(asc(memoryInsight.id))
}
