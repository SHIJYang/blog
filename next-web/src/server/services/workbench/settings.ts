import { and, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { blogConfig } from '../../db/schema'
import { clearCache } from '../../cache'

export const WORKBENCH_TOKEN_KEY = 'workbench_github_token'
export const WORKBENCH_PREFIX_KEY = 'workbench_download_prefix'
export const WORKBENCH_MODE_KEY = 'workbench_download_mode'

export type WorkbenchDownloadMode = 'redirect' | 'proxy'

export type WorkbenchSettingsView = {
  hasToken: boolean
  tokenSource: 'config' | 'env' | 'none'
  tokenMask: string
  downloadPrefix: string
  downloadMode: WorkbenchDownloadMode
}

async function readConfigValue(key: string): Promise<string> {
  const db = getDb()
  const [row] = await db
    .select({ value: blogConfig.configValue })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, key), eq(blogConfig.isDeleted, 0)))
    .limit(1)
  return row?.value ?? ''
}

async function upsertConfig(key: string, name: string, value: string, isSecret: number) {
  const db = getDb()
  // blog_config.config_key 为全表唯一约束（含软删行），存在则复活并覆盖
  const [existing] = await db
    .select({ id: blogConfig.id })
    .from(blogConfig)
    .where(eq(blogConfig.configKey, key))
    .limit(1)
  if (existing) {
    await db
      .update(blogConfig)
      .set({
        configName: name,
        configValue: value,
        isPublic: 0,
        isSecret,
        isDeleted: 0,
        updateTime: new Date(),
      })
      .where(eq(blogConfig.id, existing.id))
  } else {
    await db.insert(blogConfig).values({
      configKey: key,
      configName: name,
      configValue: value,
      isPublic: 0,
      isSecret,
    })
  }
  clearCache('public:configs')
}

export async function getGithubToken(): Promise<string> {
  const configToken = (await readConfigValue(WORKBENCH_TOKEN_KEY)).trim()
  if (configToken) return configToken
  return (process.env.GITHUB_TOKEN ?? '').trim()
}

export async function getDownloadPrefix(): Promise<string> {
  return (await readConfigValue(WORKBENCH_PREFIX_KEY)).trim()
}

export async function getDownloadMode(): Promise<WorkbenchDownloadMode> {
  const value = (await readConfigValue(WORKBENCH_MODE_KEY)).trim().toLowerCase()
  return value === 'proxy' ? 'proxy' : 'redirect'
}

export async function getWorkbenchSettings(): Promise<WorkbenchSettingsView> {
  const configToken = (await readConfigValue(WORKBENCH_TOKEN_KEY)).trim()
  const envToken = (process.env.GITHUB_TOKEN ?? '').trim()
  const effective = configToken || envToken
  const prefix = await readConfigValue(WORKBENCH_PREFIX_KEY)
  const mode = await getDownloadMode()
  return {
    hasToken: Boolean(effective),
    tokenSource: configToken ? 'config' : envToken ? 'env' : 'none',
    tokenMask: effective ? `••••${effective.slice(-4)}` : '',
    downloadPrefix: prefix,
    downloadMode: mode,
  }
}

export async function saveWorkbenchSettings(input: {
  githubToken?: string | null
  downloadPrefix?: string
  downloadMode?: WorkbenchDownloadMode
}): Promise<WorkbenchSettingsView> {
  if (input.githubToken !== undefined) {
    const token = (input.githubToken ?? '').trim()
    if (token) {
      await upsertConfig(WORKBENCH_TOKEN_KEY, '工作台 GitHub Token', token, 1)
    } else {
      // 显式传 null 表示清除后台保存的 Token（仍可回退环境变量）
      await upsertConfig(WORKBENCH_TOKEN_KEY, '工作台 GitHub Token', '', 1)
    }
  }
  if (input.downloadPrefix !== undefined) {
    await upsertConfig(
      WORKBENCH_PREFIX_KEY,
      '工作台下载加速前缀',
      input.downloadPrefix.trim(),
      0,
    )
  }
  if (input.downloadMode !== undefined) {
    const mode = input.downloadMode === 'proxy' ? 'proxy' : 'redirect'
    await upsertConfig(WORKBENCH_MODE_KEY, '工作台下载方式', mode, 0)
  }
  clearCache('public:workbench')
  return getWorkbenchSettings()
}
