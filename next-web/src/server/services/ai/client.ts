import { and, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { blogConfig } from '../../db/schema'
import { AppError } from '../../http/result'
import { resolveActiveProvider } from './provider'

/**
 * Agnes / OpenAI 兼容 AI 网关（对应旧后端 AgnesAiClient）。
 * - Chat：实时解析 ai_provider 中激活的供应商
 * - Embedding：固定走 SiliconFlow（blog_config.siliconflow_api_key），bge-m3 1024 维
 */

const CHAT_URL_FALLBACK = 'https://api.agnes-ai.cn/v1/chat/completions'
const EMBEDDING_URL = process.env.EMBEDDING_URL ?? 'https://api.siliconflow.cn/v1/embeddings'
const EMBEDDING_MODEL = process.env.EMBEDDING_MODEL ?? 'BAAI/bge-m3'
const SILICONFLOW_API_KEY_CONFIG = 'siliconflow_api_key'

export type ChatContent = string | { content: unknown }

export async function getConfigValue(key: string): Promise<string | null> {
  const db = getDb()
  const [row] = await db
    .select({ value: blogConfig.configValue })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, key), eq(blogConfig.isDeleted, 0)))
    .limit(1)
  return row?.value ?? null
}

function buildMessages(systemPrompt: string | null | undefined, userMessages: ChatContent[]) {
  const messages: Record<string, unknown>[] = []
  if (systemPrompt && systemPrompt.trim()) {
    messages.push({ role: 'system', content: systemPrompt })
  }
  for (const content of userMessages) {
    if (content && typeof content === 'object' && 'content' in content) {
      messages.push({ role: 'user', ...(content as Record<string, unknown>) })
    } else {
      messages.push({ role: 'user', content: content as string })
    }
  }
  return messages
}

/** Chat 补全（纯文本 / 多模态） */
export async function chat(
  systemPrompt: string | null | undefined,
  userMessages: ChatContent[],
  maxTokens = 1024,
  temperature = 0.8,
): Promise<string> {
  const provider = await resolveActiveProvider()
  const url = provider.baseUrl || CHAT_URL_FALLBACK

  let response: Response
  try {
    response = await fetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${provider.apiKey}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({
        model: provider.model,
        messages: buildMessages(systemPrompt, userMessages),
        max_tokens: maxTokens,
        temperature,
      }),
      signal: AbortSignal.timeout(90_000),
    })
  } catch (error) {
    console.error('[ai] chat 请求失败:', (error as Error).message)
    throw new AppError(500, 'AI 服务暂时不可用，请稍后再试')
  }

  const payload = (await response.json().catch(() => null)) as
    | { choices?: { message?: { content?: string } }[]; error?: { message?: string } }
    | null

  if (!response.ok || !payload) {
    console.error('[ai] chat 返回异常:', response.status, payload?.error?.message ?? '')
    throw new AppError(500, 'AI 服务暂时不可用，请稍后再试')
  }

  const content = payload.choices?.[0]?.message?.content
  if (typeof content !== 'string') {
    throw new AppError(500, 'AI 返回内容为空，请稍后再试')
  }
  return content.trim()
}

/** 多模态图片消息构造：data URL 或 http(s) URL 均可 */
export function imageMessage(imageUrl: string, prompt: string): ChatContent {
  return {
    content: [
      { type: 'text', text: prompt },
      { type: 'image_url', image_url: { url: imageUrl } },
    ],
  }
}

/** 生成文本向量；未配置 Key 或调用失败返回 null（上层走关键词降级） */
export async function embed(text: string): Promise<number[] | null> {
  if (!text || !text.trim()) return null
  const apiKey = await getConfigValue(SILICONFLOW_API_KEY_CONFIG)
  if (!apiKey || !apiKey.trim()) {
    console.warn('[ai] 未配置 siliconflow_api_key，向量检索降级为关键词匹配')
    return null
  }

  try {
    const response = await fetch(EMBEDDING_URL, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${apiKey.trim()}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({ model: EMBEDDING_MODEL, input: text }),
      signal: AbortSignal.timeout(60_000),
    })
    if (!response.ok) return null
    const payload = (await response.json().catch(() => null)) as
      | { data?: { embedding?: number[] }[] }
      | null
    const values = payload?.data?.[0]?.embedding
    if (!Array.isArray(values) || values.length === 0) return null
    return values.map((value) => Number(value))
  } catch (error) {
    console.warn('[ai] Embedding 失败，降级关键词匹配:', (error as Error).message)
    return null
  }
}

/** L2 归一化 */
export function normalizeVector(vector: number[]): number[] {
  let sum = 0
  for (const value of vector) sum += value * value
  const norm = Math.sqrt(sum)
  if (norm === 0) return vector
  return vector.map((value) => value / norm)
}

/** pgvector 文本格式：[0.1,0.2,...] */
export function vectorToSqlLiteral(vector: number[]): string {
  return `[${vector.join(',')}]`
}
