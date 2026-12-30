import { and, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { blogConfig } from '../../db/schema'
import { isKnownAgentTool, listAgentToolDefinitions } from './agent-tools'
import { AI_SKILLS } from './skills'

/**
 * Agent Skill / Tool 开关配置。
 *
 * 不改表结构：持久化在 blog_config（config_key = ai.agent.config，私有配置），
 * 未配置时使用代码注册表默认值，数据库异常时也只是回退默认配置。
 */
export const AGENT_SETTINGS_CONFIG_KEY = 'ai.agent.config'
const AGENT_SETTINGS_CONFIG_NAME = 'AI Agent 能力配置'

export interface AgentSkillSetting {
  enabled: boolean
  allowedTools: string[]
}

export interface AgentToolSetting {
  enabled: boolean
}

export interface AgentSettings {
  skills: Record<string, AgentSkillSetting>
  tools: Record<string, AgentToolSetting>
}

export function defaultAgentSettings(): AgentSettings {
  const skills: AgentSettings['skills'] = {}
  for (const skill of Object.values(AI_SKILLS)) {
    skills[skill.code] = {
      enabled: true,
      allowedTools: [...skill.allowedTools],
    }
  }
  const tools: AgentSettings['tools'] = {}
  for (const definition of listAgentToolDefinitions()) {
    tools[definition.name] = { enabled: true }
  }
  return { skills, tools }
}

function sanitizeSettings(raw: unknown): AgentSettings {
  const defaults = defaultAgentSettings()
  if (!raw || typeof raw !== 'object') return defaults
  const record = raw as { skills?: unknown; tools?: unknown }

  if (record.skills && typeof record.skills === 'object') {
    for (const [code, value] of Object.entries(record.skills as Record<string, unknown>)) {
      if (!defaults.skills[code] || !value || typeof value !== 'object') continue
      const row = value as { enabled?: unknown; allowedTools?: unknown }
      const allowedTools = Array.isArray(row.allowedTools)
        ? row.allowedTools
            .filter((item): item is string => typeof item === 'string' && isKnownAgentTool(item))
            .slice(0, 20)
        : defaults.skills[code].allowedTools
      defaults.skills[code] = {
        enabled: row.enabled !== false,
        allowedTools: [...new Set(allowedTools)],
      }
    }
  }

  if (record.tools && typeof record.tools === 'object') {
    for (const [name, value] of Object.entries(record.tools as Record<string, unknown>)) {
      if (!defaults.tools[name] || !value || typeof value !== 'object') continue
      const row = value as { enabled?: unknown }
      defaults.tools[name] = { enabled: row.enabled !== false }
    }
  }
  return defaults
}

const SETTINGS_CACHE_TTL_MS = 30_000
let settingsCache: { value: AgentSettings; expiresAt: number } | null = null

export function invalidateAgentSettingsCache(): void {
  settingsCache = null
}

export async function getAgentSettings(): Promise<AgentSettings> {
  const now = Date.now()
  if (settingsCache && settingsCache.expiresAt > now) return settingsCache.value
  try {
    const db = getDb()
    const [row] = await db
      .select({ value: blogConfig.configValue })
      .from(blogConfig)
      .where(and(eq(blogConfig.configKey, AGENT_SETTINGS_CONFIG_KEY), eq(blogConfig.isDeleted, 0)))
      .limit(1)
    const settings = row?.value?.trim()
      ? sanitizeSettings(JSON.parse(row.value))
      : defaultAgentSettings()
    settingsCache = { value: settings, expiresAt: now + SETTINGS_CACHE_TTL_MS }
    return settings
  } catch (error) {
    console.warn('[ai-agent] 读取 Agent 配置失败，使用默认配置:', (error as Error).message)
    return defaultAgentSettings()
  }
}

export async function isAgentSkillEnabled(code: string): Promise<boolean> {
  const settings = await getAgentSettings()
  return settings.skills[code]?.enabled !== false
}

export async function saveAgentSettings(input: {
  skills?: Array<{ code: string; enabled: boolean; allowedTools: string[] }>
  tools?: Array<{ name: string; enabled: boolean }>
}): Promise<AgentSettings> {
  const current = await getAgentSettings()
  const next: AgentSettings = {
    skills: { ...current.skills },
    tools: { ...current.tools },
  }
  for (const item of input.skills ?? []) {
    if (!next.skills[item.code]) continue
    next.skills[item.code] = {
      enabled: item.enabled,
      allowedTools: [
        ...new Set(item.allowedTools.filter((name) => isKnownAgentTool(name))),
      ].slice(0, 20),
    }
  }
  for (const item of input.tools ?? []) {
    if (!next.tools[item.name]) continue
    next.tools[item.name] = { enabled: item.enabled }
  }

  const value = JSON.stringify(next)
  const db = getDb()
  const [existing] = await db
    .select({ id: blogConfig.id })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, AGENT_SETTINGS_CONFIG_KEY), eq(blogConfig.isDeleted, 0)))
    .limit(1)
  if (existing) {
    await db
      .update(blogConfig)
      .set({ configValue: value, configName: AGENT_SETTINGS_CONFIG_NAME, updateTime: new Date() })
      .where(eq(blogConfig.id, existing.id))
  } else {
    await db.insert(blogConfig).values({
      configKey: AGENT_SETTINGS_CONFIG_KEY,
      configValue: value,
      configName: AGENT_SETTINGS_CONFIG_NAME,
      isPublic: 0,
      isSecret: 0,
    })
  }
  settingsCache = { value: next, expiresAt: Date.now() + SETTINGS_CACHE_TTL_MS }
  return next
}
