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
      model: 'agnes-2.5-flash',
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

/** 解析当前对话供应商参数，供 chat 调用 */
export async function resolveActiveProvider(): Promise<ResolvedProvider & { baseUrl: string; name: string }> {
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
  return {
    name: provider.name,
    baseUrl: provider.baseUrl,
    url: provider.baseUrl,
    model: provider.model,
    apiKey: provider.apiKey,
  }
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
}

export async function activateProvider(id: number) {
  const db = getDb()
  const [existing] = await db.select().from(aiProvider).where(eq(aiProvider.id, id)).limit(1)
  if (!existing) throw new AppError(404, '供应商不存在')
  if (existing.enabled !== 1) throw new AppError(400, '请先启用该供应商再激活')

  await db.update(aiProvider).set({ isActive: 0, updateTime: new Date() }).where(ne(aiProvider.id, id))
  await db.update(aiProvider).set({ isActive: 1, updateTime: new Date() }).where(eq(aiProvider.id, id))
}

export async function testProvider(id: number) {
  const db = getDb()
  const [provider] = await db.select().from(aiProvider).where(eq(aiProvider.id, id)).limit(1)
  if (!provider) throw new AppError(404, '供应商不存在')
  if (!provider.apiKey?.trim()) {
    return { reachable: 'false', message: '该供应商未配置 API Key' }
  }
  try {
    await resolveActiveProvider()
    return {
      reachable: 'true',
      message: '配置已就绪（联通测试需实际发一次对话验证）',
      provider: provider.name,
    }
  } catch (error) {
    return { reachable: 'false', message: (error as AppError).message }
  }
}
