import { and, asc, eq, ne, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { aiProvider, blogConfig, type AiProviderRow } from '../../db/schema'
import { AppError } from '../../http/result'

/**
 * AI 对话供应商（对应旧后端 AiProviderService）。
 * 每行一个 OpenAI 兼容供应商；is_active=1 唯一。
 * Key 回传为空或脱敏（含 *）时保留库中原值。
 */

export type ProviderInput = {
  name: string
  baseUrl: string
  apiKey?: string | null
  model: string
  enabled?: number
}

export function maskApiKey(key: string): string {
  if (!key) return ''
  if (key.length < 6) return '***'
  return `${key.slice(0, 4)}****${key.slice(-2)}`
}

export async function ensureDefaultProviders() {
  const db = getDb()
  const [countRow] = await db.select({ value: sql<number>`count(*)::int` }).from(aiProvider)
  if (Number(countRow?.value ?? 0) > 0) return

  await db.insert(aiProvider).values([
    {
      name: 'Agnes',
      baseUrl: 'https://api.agnes-ai.cn/v1/chat/completions',
      apiKey: '',
      model: 'agnes-3.0-flash',
      isActive: 1,
      enabled: 1,
    },
    {
      name: 'DeepSeek',
      baseUrl: 'https://api.deepseek.com/v1/chat/completions',
      apiKey: '',
      model: 'deepseek-v4-flash',
      isActive: 0,
      enabled: 1,
    },
  ])

  const [legacy] = await db
    .select({ value: blogConfig.configValue })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, 'agnes_api_key'), eq(blogConfig.isDeleted, 0)))
    .limit(1)
  if (legacy?.value?.trim()) {
    await db
      .update(aiProvider)
      .set({ apiKey: legacy.value.trim(), updateTime: new Date() })
      .where(and(eq(aiProvider.name, 'Agnes'), eq(aiProvider.apiKey, '')))
  }
  invalidateProviderCache()
}

export async function listProviders() {
  await ensureDefaultProviders()
  const db = getDb()
  return db.select().from(aiProvider).orderBy(asc(aiProvider.createTime))
}

async function getActiveProvider(): Promise<AiProviderRow | undefined> {
  await ensureDefaultProviders()
  const db = getDb()
  const [row] = await db.select().from(aiProvider).where(eq(aiProvider.isActive, 1)).limit(1)
  return row
}

export type ResolvedProvider = { url: string; model: string; apiKey: string }

const PROVIDER_CACHE_TTL_MS = 30_000
let activeProviderCache: {
  value: ResolvedProvider & { baseUrl: string; name: string }
  expiresAt: number
} | null = null

export function invalidateProviderCache(): void {
  activeProviderCache = null
}

/** 解析当前对话供应商参数，供 chat / Agent 调用；30 秒进程内缓存，管理端变更立即失效 */
export async function resolveActiveProvider(): Promise<ResolvedProvider & { baseUrl: string; name: string }> {
  const now = Date.now()
  if (activeProviderCache && activeProviderCache.expiresAt > now) {
    return activeProviderCache.value
  }
  const provider = await getActiveProvider()
  if (!provider) {
    throw new AppError(500, '未配置 AI 对话供应商，请在后台添加并激活')
  }
  if (!provider.enabled) {
    throw new AppError(500, '当前 AI 对话供应商未启用')
  }
  if (!provider.apiKey?.trim()) {
    throw new AppError(500, `当前 AI 对话供应商（${provider.name}）未配置 API Key`)
  }
  if (!provider.baseUrl?.trim() || !provider.model?.trim()) {
    throw new AppError(500, `当前 AI 对话供应商（${provider.name}）接口地址或模型未配置`)
  }
  const resolved = {
    name: provider.name,
    baseUrl: provider.baseUrl,
    url: provider.baseUrl,
    model: provider.model,
    apiKey: provider.apiKey,
  }
  activeProviderCache = { value: resolved, expiresAt: now + PROVIDER_CACHE_TTL_MS }
  return resolved
}

async function ensureAtLeastOneActive() {
  const active = await getActiveProvider()
  if (active) return
  const db = getDb()
  const [first] = await db
    .select()
    .from(aiProvider)
    .where(eq(aiProvider.enabled, 1))
    .orderBy(asc(aiProvider.id))
    .limit(1)
  if (first) {
    await db
      .update(aiProvider)
      .set({ isActive: 1, updateTime: new Date() })
      .where(eq(aiProvider.id, first.id))
  }
}

export async function createProvider(input: ProviderInput) {
  await ensureDefaultProviders()
  const db = getDb()
  const [row] = await db
    .insert(aiProvider)
    .values({
      name: input.name,
      baseUrl: input.baseUrl,
      apiKey: input.apiKey ?? '',
      model: input.model,
      isActive: 0,
      enabled: input.enabled ?? 1,
    })
    .returning()
  await ensureAtLeastOneActive()
  invalidateProviderCache()
  return row
}

export async function updateProvider(id: number, input: ProviderInput) {
  const db = getDb()
  const [existing] = await db.select().from(aiProvider).where(eq(aiProvider.id, id)).limit(1)
  if (!existing) throw new AppError(404, '供应商不存在')

  const incomingKey = input.apiKey ?? ''
  const nextKey = incomingKey.trim() && !incomingKey.includes('*') ? incomingKey.trim() : existing.apiKey

  let isActive = existing.isActive
  let enabled = input.enabled ?? existing.enabled
  if (input.enabled === 0 && existing.isActive === 1) {
    isActive = 0
  }

  const [row] = await db
    .update(aiProvider)
    .set({
      name: input.name,
      baseUrl: input.baseUrl,
      model: input.model,
      apiKey: nextKey,
      enabled,
      isActive,
      updateTime: new Date(),
    })
    .where(eq(aiProvider.id, id))
    .returning()

  await ensureAtLeastOneActive()
  invalidateProviderCache()
  return row
}

export async function deleteProvider(id: number) {
  const db = getDb()
  const [existing] = await db.select().from(aiProvider).where(eq(aiProvider.id, id)).limit(1)
  if (!existing) return
  if (existing.isActive === 1) {
    throw new AppError(400, '不能删除当前激活的供应商，请先切换激活')
  }
  await db.delete(aiProvider).where(eq(aiProvider.id, id))
  invalidateProviderCache()
}

export async function activateProvider(id: number) {
  const db = getDb()
  const [existing] = await db.select().from(aiProvider).where(eq(aiProvider.id, id)).limit(1)
  if (!existing) throw new AppError(404, '供应商不存在')
  if (existing.enabled !== 1) throw new AppError(400, '请先启用该供应商再激活')

  await db.update(aiProvider).set({ isActive: 0, updateTime: new Date() }).where(ne(aiProvider.id, id))
  await db.update(aiProvider).set({ isActive: 1, updateTime: new Date() }).where(eq(aiProvider.id, id))
  invalidateProviderCache()
}

export async function testProvider(id: number) {
  const db = getDb()
  const [provider] = await db.select().from(aiProvider).where(eq(aiProvider.id, id)).limit(1)
  if (!provider) throw new AppError(404, '供应商不存在')
  if (!provider.enabled) {
    return { reachable: 'false', message: '该供应商已停用，请先启用' }
  }
  if (!provider.apiKey?.trim()) {
    return { reachable: 'false', message: '该供应商未配置 API Key' }
  }
  if (!provider.baseUrl?.trim() || !provider.model?.trim()) {
    return { reachable: 'false', message: '该供应商未配置接口地址或模型' }
  }
  try {
    const response = await fetch(provider.baseUrl, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${provider.apiKey.trim()}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      body: JSON.stringify({
        model: provider.model.trim(),
        messages: [{ role: 'user', content: 'ping' }],
        max_tokens: 8,
        stream: false,
      }),
      signal: AbortSignal.timeout(10_000),
    })
    if (!response.ok) {
      return {
        reachable: 'false',
        message: `供应商返回 HTTP ${response.status}`,
        provider: provider.name,
      }
    }
    return {
      reachable: 'true',
      message: '连接成功，模型可返回响应',
      provider: provider.name,
    }
  } catch (error) {
    return {
      reachable: 'false',
      message: `连接失败：${(error as Error).message}`,
      provider: provider.name,
    }
  }
}
