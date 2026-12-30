import { and, asc, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { memoryInsight } from '../../db/schema'
import { AppError } from '../../http/result'
import { chat, embed, normalizeVector } from '../ai/client'
import { isAgentSkillEnabled } from '../ai/settings'
import { resolveSkillPrompt } from '../ai/skills'
import { INSIGHT_SOURCE, truncate } from './common'
import { mapToCanonical } from './emotion'

/**
 * 记忆闪光点（对应旧后端 MemoryInsightService）。
 * 凝聚后 AI 提炼 1-5 条，用户也可手动增删；每条独立向量化。
 *
 * 与旧实现的差异：
 * - 结构化输出（content + emotion），补上 emotion 字段供召回情绪加成与前端展示
 * - 先成功提炼再替换旧 AI 条目，提炼失败不会清空已有闪光点
 * - 与用户手动添加的条目去重
 * - 向量化并行执行、批量入库，返回体不包含 embedding
 */
const SYSTEM_PROMPT =
  '你是拾光碎念的闪光点提炼器，只提炼真实、具体、值得被记住的瞬间，不编造、不空泛。' +
  '你只输出 JSON，不输出任何解释。'

const MAX_INSIGHTS = 5
const MAX_CONTENT = 200
const MAX_TITLE_CHARS = 128
const MAX_DIARY_CHARS = 3000
const MAX_CONVERSATION_CHARS = 4000
const EMOTION_HINT = '松弛/治愈/疲惫/开心/平淡/想念/充实'

/** 超长时保留最近的对话内容，避免 prompt 无限膨胀 */
function clampTail(text: string, max: number) {
  return text.length <= max ? text : text.slice(-max)
}

/** 对外返回字段，刻意不含 embedding */
const INSIGHT_COLUMNS = {
  id: memoryInsight.id,
  memoryId: memoryInsight.memoryId,
  content: memoryInsight.content,
  emotion: memoryInsight.emotion,
  source: memoryInsight.source,
  createTime: memoryInsight.createTime,
}

export type InsightVo = {
  id: number
  memoryId: number
  content: string
  emotion: string | null
  source: number
  createTime: Date
}

type InsightDraft = { content: string; emotion: string | null }

function cleanLine(line: string) {
  return line
    .replace(/\s+/g, ' ')
    .replace(/^\s*(?:[-•*]|\d+[.、)])\s*/, '')
    .replace(/^\*\*(.*)\*\*$/, '$1')
    .replace(/^["“”'‘’]|["“”'‘’]$/g, '')
    .trim()
}

/** 比较用归一化：去空白与常见标点，忽略大小写 */
function normalizeForCompare(text: string) {
  return text
    .replace(/\s+/g, '')
    .replace(/[，。！？、,.!?"“”'‘’()（）:：;；]/g, '')
    .toLowerCase()
}

/** 解析模型输出：优先 JSON 数组，失败时回退为逐行文本 */
function parseDrafts(raw: string): InsightDraft[] {
  const text = raw.replace(/```(?:json)?/gi, '').replace(/```/g, '').trim()
  const start = text.indexOf('[')
  const end = text.lastIndexOf(']')
  if (start >= 0 && end > start) {
    try {
      const parsed: unknown = JSON.parse(text.slice(start, end + 1))
      if (Array.isArray(parsed)) {
        const drafts: InsightDraft[] = []
        for (const item of parsed) {
          if (typeof item === 'string') {
            drafts.push({ content: cleanLine(item), emotion: null })
            continue
          }
          if (item && typeof item === 'object') {
            const record = item as Record<string, unknown>
            const content = cleanLine(String(record.content ?? record.text ?? ''))
            const emotionRaw = String(record.emotion ?? record.mood ?? '').trim()
            drafts.push({ content, emotion: emotionRaw || null })
          }
        }
        return drafts
      }
    } catch {
      // 模型偶尔输出非法 JSON，走逐行兜底
    }
  }
  return text.split('\n').map((line) => ({ content: cleanLine(line), emotion: null }))
}

/** 去空、去重（含已有点）、限长、规范情绪 */
function sanitize(drafts: InsightDraft[], existing: string[]): InsightDraft[] {
  const seen = new Set(existing.map(normalizeForCompare).filter(Boolean))
  const result: InsightDraft[] = []
  for (const draft of drafts) {
    const content = draft.content.slice(0, MAX_CONTENT).trim()
    if (!content) continue
    const key = normalizeForCompare(content)
    if (seen.has(key)) continue
    seen.add(key)
    result.push({
      content,
      emotion: draft.emotion ? mapToCanonical(truncate(draft.emotion, 32)) : null,
    })
    if (result.length >= MAX_INSIGHTS) break
  }
  return result
}

/**
 * 用 AI 把日记/对话提炼成若干「闪光点」。
 * 调用失败会抛出异常，交由上层决定是否保留旧数据。
 */
export async function extractInsights(
  source: {
    title?: string | null
    diary?: string | null
    conversation?: string | null
  },
  existing: string[] = [],
): Promise<InsightDraft[]> {
  const title = truncate(source.title?.trim() || '', MAX_TITLE_CHARS)
  const diary = truncate(source.diary?.trim() || '', MAX_DIARY_CHARS)
  const conversation = clampTail(source.conversation?.trim() || '', MAX_CONVERSATION_CHARS)
  if (!diary && !conversation && !title) return []

  const prompt = `下面是一段私人记忆，请提炼出其中最值得被记住的「闪光点」：具体的事、真实的情绪、有画面感的瞬间、自己在意的小细节。
要求：
- 每条只保留一个独立、具体、有信息量的点，不要流水账、不要复述全文、不要空泛的感慨。
- 用第一人称「我」，语气自然，像自己会记住的那句话。
- 最多 ${MAX_INSIGHTS} 条，每条不超过 40 字；如果没有值得记住的，输出空数组 []。
- 严格输出 JSON 数组，不要 Markdown、不要代码块、不要任何解释。
- 每个元素形如 {"content":"一句闪光点","emotion":"一个中文情绪词"}。
- emotion 从 ${EMOTION_HINT} 中选最贴合的一个，允许更具体的双字词。

【记忆标题】
${title || '（无）'}

【日记正文】
${diary || '（无）'}

【对话记录】
${conversation || '（无）'}
${
  existing.length > 0
    ? `\n【已有闪光点（不要重复表达）】\n${existing.map((item) => `- ${item}`).join('\n')}\n`
    : ''
}`

  let raw: string
  try {
    if (!(await isAgentSkillEnabled('shiguang.insight_extract'))) {
      throw new Error('闪光点提炼已在后台停用')
    }
    const systemPrompt = await resolveSkillPrompt('shiguang.insight_extract', SYSTEM_PROMPT, {
      applyPersona: false,
    })
    raw = await chat(systemPrompt, [prompt], 800, 0.5)
  } catch (error) {
    console.warn('[memory] 闪光点提炼失败:', (error as Error).message)
    throw new AppError(500, '闪光点提炼失败，请稍后再试')
  }
  if (!raw.trim()) return []

  const drafts = sanitize(parseDrafts(raw), existing)
  console.info('[memory] 闪光点提炼完成:', { 输入字数: diary.length + conversation.length, 提炼条数: drafts.length })
  return drafts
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
export async function addInsight(
  userId: number,
  memoryId: number,
  content: string,
): Promise<InsightVo> {
  if (!content?.trim()) throw new AppError(400, '闪光点内容不能为空')
  const text = content.trim().slice(0, MAX_CONTENT)

  const db = getDb()
  const [duplicate] = await db
    .select(INSIGHT_COLUMNS)
    .from(memoryInsight)
    .where(
      and(
        eq(memoryInsight.userId, userId),
        eq(memoryInsight.memoryId, memoryId),
        eq(memoryInsight.isDeleted, 0),
        eq(memoryInsight.content, text),
      ),
    )
    .limit(1)
  if (duplicate) return duplicate

  const embedding = await embedOrNull(text)
  const [row] = await db
    .insert(memoryInsight)
    .values({
      userId,
      memoryId,
      content: text,
      source: INSIGHT_SOURCE.USER,
      embedding,
    })
    .returning(INSIGHT_COLUMNS)
  return row
}

/** 删除一条闪光点（软删） */
export async function deleteInsight(userId: number, insightId: number) {
  const db = getDb()
  const [insight] = await db
    .select()
    .from(memoryInsight)
    .where(and(eq(memoryInsight.id, insightId), eq(memoryInsight.isDeleted, 0)))
    .limit(1)
  if (!insight) throw new AppError(404, '闪光点不存在')
  if (insight.userId !== userId) {
    throw new AppError(403, '无权删除他人的闪光点')
  }

  await db
    .update(memoryInsight)
    .set({ isDeleted: 1 })
    .where(eq(memoryInsight.id, insightId))
}

/** 为一条记忆生成闪光点：先提炼成功，再替换旧 AI 条目，保留用户手动的 */
export async function generateForMemory(
  userId: number,
  memoryId: number,
  title: string,
  diary: string,
  conversation: string,
): Promise<InsightVo[]> {
  const db = getDb()
  const manual = await db
    .select({ content: memoryInsight.content })
    .from(memoryInsight)
    .where(
      and(
        eq(memoryInsight.userId, userId),
        eq(memoryInsight.memoryId, memoryId),
        eq(memoryInsight.source, INSIGHT_SOURCE.USER),
        eq(memoryInsight.isDeleted, 0),
      ),
    )

  // 提炼失败会抛错，此时不动旧条目，避免数据丢失
  const points = await extractInsights(
    { title, diary, conversation },
    manual.map((row) => row.content),
  )

  // 向量化放在事务外，缩短事务持有时间
  const embeddings = await Promise.all(points.map((point) => embedOrNull(point.content)))

  // 软删旧 AI 条目与写入新条目放在同一事务，避免中途失败导致已有闪光点丢失
  const rows = await db.transaction(async (tx) => {
    await tx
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

    if (points.length === 0) return [] as InsightVo[]

    return tx
      .insert(memoryInsight)
      .values(
        points.map((point, index) => ({
          userId,
          memoryId,
          content: point.content,
          emotion: point.emotion,
          source: INSIGHT_SOURCE.AI,
          embedding: embeddings[index] ?? null,
        })),
      )
      .returning(INSIGHT_COLUMNS)
  })

  console.info('[memory] 闪光点入库完成:', { userId, memoryId, 共: rows.length })
  return rows
}

export async function listByMemoryId(userId: number, memoryId: number): Promise<InsightVo[]> {
  const db = getDb()
  return db
    .select(INSIGHT_COLUMNS)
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
