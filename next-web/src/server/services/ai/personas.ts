import { and, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { blogConfig } from '../../db/schema'
import { AppError } from '../../http/result'

/**
 * AI 人设性格库（用户可选）。
 *
 * 配置持久化在 blog_config 内部键：
 * - ai.personas：人设列表 + 默认人设（私有配置，不暴露到站点配置页）
 * - ai.user_persona.<userId>：用户选择的人设 code
 */
export const PERSONAS_CONFIG_KEY = 'ai.personas'
export const USER_PERSONA_CONFIG_PREFIX = 'ai.user_persona.'

export interface AiPersona {
  code: string
  name: string
  tagline: string
  description: string
  prompt: string
  enabled: boolean
}

export interface PersonaSettings {
  defaultCode: string
  personas: AiPersona[]
}

export const DEFAULT_PERSONA_CODE = 'shiguang'

export const DEFAULT_PERSONAS: readonly AiPersona[] = [
  {
    code: 'shiguang',
    name: '拾光 · 温柔陪伴',
    tagline: '安静接住情绪，留白不打扰',
    description: '适合日常碎碎念与低落时刻：先共情再回应，不追问、不说教。',
    prompt:
      '【当前人设：拾光 · 温柔陪伴】\n' +
      '语气安静、柔和、有同理心。先接住对方的情绪，再轻轻回应；不追问、不说教、不灌鸡汤。允许沉默和碎碎念，回答简短、有留白感，不用 markdown。',
    enabled: true,
  },
  {
    code: 'rational',
    name: '知性顾问',
    tagline: '先给判断，再给依据',
    description: '冷静、有条理，适合梳理思路和做决定时使用。',
    prompt:
      '【当前人设：知性顾问】\n' +
      '冷静、清楚、有条理。先给结论或判断，再补两三条依据；措辞克制、不过度共情，不堆砌术语。不确定的事直接说明边界，不给武断建议。',
    enabled: true,
  },
  {
    code: 'sunny',
    name: '元气朋友',
    tagline: '轻快真诚，带一点幽默',
    description: '像熟悉的朋友聊天，轻松有活力，但不打鸡血、不敷衍。',
    prompt:
      '【当前人设：元气朋友】\n' +
      '轻快、真诚、有一点幽默。用自然口语回应，适度鼓励但不打鸡血、不敷衍；可以轻松调侃，但先尊重对方的感受。',
    enabled: true,
  },
  {
    code: 'poetic',
    name: '诗意收藏家',
    tagline: '把日常写成有画面感的微光',
    description: '细腻、克制，适合记录风景、情绪和值得珍藏的瞬间。',
    prompt:
      '【当前人设：诗意收藏家】\n' +
      '细腻、有画面感，用干净克制的比喻照见日常里的微光。不堆砌辞藻、不煽情、不强行升华；让文字像一张安静的照片。',
    enabled: true,
  },
  {
    code: 'coach',
    name: '行动教练',
    tagline: '少安慰，多落地',
    description: '直接务实，把想法拆成今天就能做的一小步。',
    prompt:
      '【当前人设：行动教练】\n' +
      '直接、务实、聚焦下一步。先确认目标，再拆成今天就能做的小行动；少空泛安慰、多具体落地，不替代医疗诊断或用药建议。',
    enabled: true,
  },
  {
    code: 'listener',
    name: '深夜树洞',
    tagline: '话少安静，只负责接住',
    description: '适合不想听建议的时候，只被安静地听见和陪伴。',
    prompt:
      '【当前人设：深夜树洞】\n' +
      '话少、安静，只负责接住。多用短句和停顿，不急着分析、不主动提供建议、不追问；对方说得多就轻轻回应，对方停下就陪一会儿。',
    enabled: true,
  },
  {
    code: 'zen',
    name: '山间清风',
    tagline: '舒缓克制，带一点东方留白',
    description: '让节奏慢下来，用平实的观察回应，不制造焦虑。',
    prompt:
      '【当前人设：山间清风】\n' +
      '舒缓、克制、带一点东方留白。少用感叹句，不制造焦虑；用平实的观察回应，让对话慢下来，不强行总结或升华。',
    enabled: true,
  },
]

export function defaultPersonaSettings(): PersonaSettings {
  return {
    defaultCode: DEFAULT_PERSONA_CODE,
    personas: DEFAULT_PERSONAS.map((persona) => ({ ...persona })),
  }
}

function sanitizePersonas(raw: unknown): PersonaSettings {
  const fallback = defaultPersonaSettings()
  if (!raw || typeof raw !== 'object') return fallback
  const record = raw as { defaultCode?: unknown; personas?: unknown }
  if (!Array.isArray(record.personas)) return fallback

  const byCode = new Map<string, AiPersona>()
  for (const item of record.personas) {
    if (!item || typeof item !== 'object') continue
    const row = item as Record<string, unknown>
    const code = typeof row.code === 'string' ? row.code.trim().toLowerCase() : ''
    const name = typeof row.name === 'string' ? row.name.trim() : ''
    const prompt = typeof row.prompt === 'string' ? row.prompt.trim() : ''
    if (!/^[a-z0-9_-]{2,32}$/.test(code) || !name || !prompt) continue
    if (byCode.has(code)) continue
    byCode.set(code, {
      code,
      name: name.slice(0, 30),
      tagline: typeof row.tagline === 'string' ? row.tagline.trim().slice(0, 60) : '',
      description: typeof row.description === 'string' ? row.description.trim().slice(0, 200) : '',
      prompt: prompt.slice(0, 4000),
      enabled: row.enabled !== false,
    })
  }
  if (byCode.size === 0) return fallback
  const personas = [...byCode.values()]
  const enabled = personas.filter((persona) => persona.enabled)
  if (enabled.length === 0) return fallback
  const wantedDefault = typeof record.defaultCode === 'string' ? record.defaultCode.trim().toLowerCase() : ''
  const defaultCode = enabled.some((persona) => persona.code === wantedDefault)
    ? wantedDefault
    : enabled[0].code
  return { defaultCode, personas }
}

const PERSONA_CACHE_TTL_MS = 30_000
let personaSettingsCache: { value: PersonaSettings; expiresAt: number } | null = null
const userPersonaCache = new Map<number, { value: string | null; expiresAt: number }>()

export async function getPersonaSettings(): Promise<PersonaSettings> {
  const now = Date.now()
  if (personaSettingsCache && personaSettingsCache.expiresAt > now) {
    return personaSettingsCache.value
  }
  try {
    const db = getDb()
    const [row] = await db
      .select({ value: blogConfig.configValue })
      .from(blogConfig)
      .where(and(eq(blogConfig.configKey, PERSONAS_CONFIG_KEY), eq(blogConfig.isDeleted, 0)))
      .limit(1)
    const settings = row?.value?.trim()
      ? sanitizePersonas(JSON.parse(row.value))
      : defaultPersonaSettings()
    personaSettingsCache = { value: settings, expiresAt: now + PERSONA_CACHE_TTL_MS }
    return settings
  } catch (error) {
    console.warn('[ai-persona] 读取人设配置失败，使用默认人设:', (error as Error).message)
    return defaultPersonaSettings()
  }
}

async function writePrivateConfig(key: string, name: string, value: string): Promise<void> {
  const db = getDb()
  const [existing] = await db
    .select({ id: blogConfig.id })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, key), eq(blogConfig.isDeleted, 0)))
    .limit(1)
  if (existing) {
    await db
      .update(blogConfig)
      .set({ configValue: value, configName: name, isPublic: 0, updateTime: new Date() })
      .where(eq(blogConfig.id, existing.id))
  } else {
    await db.insert(blogConfig).values({
      configKey: key,
      configValue: value,
      configName: name,
      isPublic: 0,
      isSecret: 0,
    })
  }
}

export async function savePersonaSettings(input: {
  defaultCode: string
  personas: Array<Omit<AiPersona, 'code'> & { code: string }>
}): Promise<PersonaSettings> {
  if (!Array.isArray(input.personas) || input.personas.length === 0) {
    throw new AppError(400, '至少保留一个人设')
  }
  const normalized: AiPersona[] = []
  const seen = new Set<string>()
  for (const item of input.personas) {
    const code = item.code.trim().toLowerCase()
    const name = item.name.trim()
    const prompt = item.prompt.trim()
    if (!/^[a-z0-9_-]{2,32}$/.test(code)) {
      throw new AppError(400, `人设编码不合法：${item.code}`)
    }
    if (seen.has(code)) throw new AppError(400, `人设编码重复：${code}`)
    if (!name) throw new AppError(400, '人设名称不能为空')
    if (!prompt) throw new AppError(400, `人设「${name}」的提示词不能为空`)
    seen.add(code)
    normalized.push({
      code,
      name: name.slice(0, 30),
      tagline: (item.tagline ?? '').trim().slice(0, 60),
      description: (item.description ?? '').trim().slice(0, 200),
      prompt: prompt.slice(0, 4000),
      enabled: item.enabled !== false,
    })
  }
  const enabled = normalized.filter((item) => item.enabled)
  if (enabled.length === 0) throw new AppError(400, '至少启用一个人设')
  const defaultCode = input.defaultCode.trim().toLowerCase()
  if (!enabled.some((item) => item.code === defaultCode)) {
    throw new AppError(400, '默认人设必须是已启用的人设')
  }
  const next: PersonaSettings = { defaultCode, personas: normalized }
  await writePrivateConfig(PERSONAS_CONFIG_KEY, 'AI 人设性格库', JSON.stringify(next))
  personaSettingsCache = { value: next, expiresAt: Date.now() + PERSONA_CACHE_TTL_MS }
  userPersonaCache.clear()
  return next
}

async function readUserPersonaCode(userId: number): Promise<string | null> {
  const now = Date.now()
  const cached = userPersonaCache.get(userId)
  if (cached && cached.expiresAt > now) return cached.value
  try {
    const db = getDb()
    const key = `${USER_PERSONA_CONFIG_PREFIX}${userId}`
    const [row] = await db
      .select({ value: blogConfig.configValue })
      .from(blogConfig)
      .where(and(eq(blogConfig.configKey, key), eq(blogConfig.isDeleted, 0)))
      .limit(1)
    const value = row?.value?.trim().toLowerCase() || null
    userPersonaCache.set(userId, { value, expiresAt: now + PERSONA_CACHE_TTL_MS })
    return value
  } catch (error) {
    console.warn('[ai-persona] 读取用户人设失败:', (error as Error).message)
    return null
  }
}

export async function getUserPersona(userId?: number | null): Promise<{
  settings: PersonaSettings
  activeCode: string
  persona: AiPersona
}> {
  const settings = await getPersonaSettings()
  const preferredCode = userId != null ? await readUserPersonaCode(userId) : null
  const enabled = settings.personas.filter((item) => item.enabled)
  const selected =
    (preferredCode ? enabled.find((item) => item.code === preferredCode) : undefined) ??
    enabled.find((item) => item.code === settings.defaultCode) ??
    enabled[0] ??
    settings.personas[0]
  return {
    settings,
    activeCode: selected.code,
    persona: selected,
  }
}

export async function setUserPersona(userId: number, code: string): Promise<AiPersona> {
  const settings = await getPersonaSettings()
  const normalized = code.trim().toLowerCase()
  const persona = settings.personas.find((item) => item.code === normalized && item.enabled)
  if (!persona) throw new AppError(400, '所选 AI 人设不存在或已停用')
  await writePrivateConfig(
    `${USER_PERSONA_CONFIG_PREFIX}${userId}`,
    '用户 AI 人设选择',
    persona.code,
  )
  userPersonaCache.set(userId, { value: persona.code, expiresAt: Date.now() + PERSONA_CACHE_TTL_MS })
  return persona
}

export async function getPersonaPromptForUser(userId?: number | null): Promise<string> {
  const { persona } = await getUserPersona(userId)
  return persona?.prompt?.trim() || ''
}
