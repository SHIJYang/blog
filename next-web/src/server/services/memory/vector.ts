import { and, eq, isNotNull, ne, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import {
  memoryEmbedding,
  memoryInsight,
  memoryNote,
  type MemoryEmbeddingRow,
} from '../../db/schema'
import { embed, normalizeVector, vectorToSqlLiteral } from '../ai/client'
import { mapToCanonical } from './emotion'
import { truncate } from './common'

/**
 * 长期记忆向量服务（对应旧后端 MemoryVectorService）。
 * DB 侧 ANN 先筛（HNSW 部分索引，封存记忆物理上不在索引里），代码侧叠加情绪加成与时序衰减。
 */

const VECTOR_KEY_MAX = 64
const SNIPPET_MAX = 500

function configNumber(key: string, fallback: number) {
  const value = Number(process.env[key] ?? fallback)
  return Number.isFinite(value) && value > 0 ? value : fallback
}

const minScore = configNumber('EMBEDDING_MIN_SCORE', 0.35)
const recallTopK = configNumber('MEMORY_RECALL_TOP_K', 3)
const emotionBoost = configNumber('MEMORY_EMOTION_BOOST', 0.25)

export type RecallVo = {
  memoryId: number
  title: string
  snippet: string
  emotion: string | null
  score: number
}

function splitTags(value: string | null | undefined): Set<string> {
  if (!value?.trim()) return new Set()
  return new Set(value.split(/[,，\s]+/).map((tag) => tag.trim()).filter(Boolean))
}

function emotionMatches(memoryEmotion: string | null, currentEmotion: string | null) {
  if (!memoryEmotion?.trim() || !currentEmotion?.trim()) return false
  const memoryTags = splitTags(memoryEmotion)
  for (const current of splitTags(currentEmotion)) {
    if (memoryTags.has(current)) return true
    const canonical = mapToCanonical(current)
    for (const memoryTag of memoryTags) {
      if (memoryTag === canonical || mapToCanonical(memoryTag) === canonical) return true
    }
  }
  return false
}

function recencyFactor(created: Date | null, now: Date) {
  if (!created) return 0
  const days = Math.floor((now.getTime() - created.getTime()) / 86_400_000)
  if (days <= 7) return 0.4
  if (days <= 30) return 0.25
  if (days <= 90) return 0.1
  return 0
}

/** 写入/覆盖记忆向量；Embedding 不可用时降级只存摘要 */
export async function storeEmbedding(
  userId: number,
  memoryId: number,
  title: string | null | undefined,
  text: string,
  privacy: number | null | undefined,
  emotion: string | null | undefined,
) {
  const db = getDb()
  const vectorKey = truncate(title?.trim() ? title : `记忆${memoryId}`, VECTOR_KEY_MAX)
  const snippet = truncate(text, SNIPPET_MAX)
  const privacyValue = privacy ?? 1

  let vector: number[] | null = null
  try {
    const raw = await embed(text)
    if (raw && raw.length > 0) vector = normalizeVector(raw)
  } catch (error) {
    console.warn('[memory] 向量化失败，降级为摘要入库:', (error as Error).message)
  }

  if (!vector) {
    await db
      .insert(memoryEmbedding)
      .values({
        userId,
        memoryId,
        vectorKey,
        textSnippet: snippet,
        privacy: privacyValue,
        emotion: emotion ?? null,
        embedding: null,
      })
      .onConflictDoUpdate({
        target: [memoryEmbedding.userId, memoryEmbedding.memoryId],
        set: {
          vectorKey,
          textSnippet: snippet,
          privacy: privacyValue,
          emotion: emotion ?? null,
          embedding: null,
          createTime: new Date(),
        },
      })
    return
  }

  await db
    .insert(memoryEmbedding)
    .values({
      userId,
      memoryId,
      vectorKey,
      textSnippet: snippet,
      privacy: privacyValue,
      emotion: emotion ?? null,
      embedding: vector,
    })
    .onConflictDoUpdate({
      target: [memoryEmbedding.userId, memoryEmbedding.memoryId],
      set: {
        vectorKey,
        textSnippet: snippet,
        privacy: privacyValue,
        emotion: emotion ?? null,
        embedding: vector,
        createTime: new Date(),
      },
    })
}

async function selectPool(userId: number, limit = 500): Promise<MemoryEmbeddingRow[]> {
  const db = getDb()
  return db
    .select()
    .from(memoryEmbedding)
    .where(and(eq(memoryEmbedding.userId, userId), ne(memoryEmbedding.privacy, 2)))
    .orderBy(sql`${memoryEmbedding.id} DESC`)
    .limit(limit)
}

/** 关键词降级召回（Embedding 不可用），同样做情绪优先 + 封存过滤 */
function keywordRecall(pool: MemoryEmbeddingRow[], queryText: string, currentEmotion: string | null) {
  if (!queryText?.trim() || pool.length === 0) return []
  const keywords = queryText
    .toLowerCase()
    .split(/[\s，。！？、,.!?]+/)
    .filter(Boolean)

  const now = new Date()
  const results: RecallVo[] = []
  for (const item of pool) {
    const text = (item.textSnippet ?? '').toLowerCase()
    const key = (item.vectorKey ?? '').toLowerCase()
    let hits = 0
    for (const keyword of keywords) {
      if (keyword.length >= 2 && (text.includes(keyword) || key.includes(keyword))) hits += 1
    }
    if (hits === 0) continue

    let score = Math.min(0.99, 0.5 + hits * 0.1)
    if (emotionMatches(item.emotion, currentEmotion)) score += emotionBoost
    score += recencyFactor(item.createTime, now)

    results.push({
      memoryId: item.memoryId,
      title: item.vectorKey,
      snippet: item.textSnippet,
      emotion: item.emotion,
      score: Math.round(Math.min(1, score) * 1000) / 1000,
    })
  }

  return results.sort((a, b) => b.score - a.score).slice(0, recallTopK)
}

/** 情绪锚点召回：情绪优先 + 内容语义 + 时序加权 + 隐私过滤 */
export async function recall(
  userId: number,
  queryText: string,
  currentEmotion: string | null,
  preparedEmbedding?: number[] | null,
): Promise<RecallVo[]> {
  const raw = preparedEmbedding !== undefined ? preparedEmbedding : await embed(queryText)
  if (!raw || raw.length === 0) {
    return keywordRecall(await selectPool(userId), queryText, currentEmotion)
  }

  const db = getDb()
  const vec = vectorToSqlLiteral(normalizeVector(raw))
  const candidateLimit = Math.max(recallTopK * 5, 20)
  const now = new Date()
  const results: RecallVo[] = []

  try {
    const memoryScore = sql<number>`1 - (${memoryEmbedding.embedding} <=> ${vec}::vector)`
    const hits = await db
      .select({
        memoryId: memoryEmbedding.memoryId,
        title: memoryEmbedding.vectorKey,
        snippet: memoryEmbedding.textSnippet,
        emotion: memoryEmbedding.emotion,
        score: memoryScore,
        createTime: memoryEmbedding.createTime,
      })
      .from(memoryEmbedding)
      .where(
        and(
          eq(memoryEmbedding.userId, userId),
          ne(memoryEmbedding.privacy, 2),
          isNotNull(memoryEmbedding.embedding),
        ),
      )
      .orderBy(sql`${memoryEmbedding.embedding} <=> ${vec}::vector`)
      .limit(candidateLimit)

    for (const hit of hits) {
      const contentScore = Number(hit.score ?? 0)
      if (!Number.isFinite(contentScore) || contentScore < minScore) continue

      let score = contentScore
      if (emotionMatches(hit.emotion, currentEmotion)) score += emotionBoost
      score *= 1 + recencyFactor(hit.createTime, now)

      results.push({
        memoryId: hit.memoryId,
        title: hit.title,
        snippet: hit.snippet,
        emotion: hit.emotion,
        score: Math.round(score * 1000) / 1000,
      })
    }
  } catch (error) {
    console.warn('[memory] 记忆向量召回失败，降级关键词:', (error as Error).message)
    return keywordRecall(await selectPool(userId), queryText, currentEmotion)
  }

  try {
    const insightScore = sql<number>`1 - (${memoryInsight.embedding} <=> ${vec}::vector)`
    const hits = await db
      .select({
        memoryId: memoryInsight.memoryId,
        title: memoryInsight.content,
        snippet: memoryInsight.content,
        emotion: memoryInsight.emotion,
        score: insightScore,
      })
      .from(memoryInsight)
      .innerJoin(memoryNote, eq(memoryNote.id, memoryInsight.memoryId))
      .where(
        and(
          eq(memoryInsight.userId, userId),
          eq(memoryInsight.isDeleted, 0),
          eq(memoryNote.isDeleted, 0),
          ne(memoryNote.privacy, 2),
          isNotNull(memoryInsight.embedding),
        ),
      )
      .orderBy(sql`${memoryInsight.embedding} <=> ${vec}::vector`)
      .limit(candidateLimit)

    for (const hit of hits) {
      const contentScore = Number(hit.score ?? 0)
      if (!Number.isFinite(contentScore) || contentScore < minScore) continue

      let score = contentScore + 0.05
      if (currentEmotion?.trim() && hit.emotion?.includes(currentEmotion.trim())) {
        score += emotionBoost
      }

      results.push({
        memoryId: hit.memoryId,
        title: hit.title,
        snippet: hit.snippet,
        emotion: hit.emotion,
        score: Math.round(score * 1000) / 1000,
      })
    }
  } catch (error) {
    console.warn('[memory] 知识点召回失败:', (error as Error).message)
  }

  return results.sort((a, b) => b.score - a.score).slice(0, recallTopK)
}

export async function removeByMemoryId(userId: number, memoryId: number) {
  const db = getDb()
  await db
    .delete(memoryEmbedding)
    .where(and(eq(memoryEmbedding.userId, userId), eq(memoryEmbedding.memoryId, memoryId)))
}
