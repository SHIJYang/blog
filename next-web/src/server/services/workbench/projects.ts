import { and, asc, count, desc, eq, ilike, or, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { workbenchProject } from '../../db/schema'
import { clearCache } from '../../cache'
import { AppError } from '../../http/result'
import { pageResult, type PageQuery } from '../../http/pagination'
import { fetchRepoPreview, parseRepoInput } from './github'
import type { WorkbenchAsset, WorkbenchProjectInput, WorkbenchRepoMeta } from './types'

export type WorkbenchProjectRow = typeof workbenchProject.$inferSelect

export type PublicWorkbenchProject = {
  id: number
  repo: string
  name: string
  description: string
  category: string | null
  tags: string[]
  featured: boolean
  sort: number
  downloadCount: number
  release: {
    tag: string
    name: string
    publishedAt: Date | string | null
    url: string | null
  } | null
  assets: {
    id: number
    name: string
    size: number
    contentType: string
  }[]
  source: { branch: string } | null
  meta: WorkbenchRepoMeta
  syncedAt: Date | null
  updateTime: Date
}

export type RefreshTarget = {
  id: number
  repo: string
  syncedAt: Date | null
  syncAttemptAt: Date | null
}

export type PublicWorkbenchPayload = {
  projects: PublicWorkbenchProject[]
  categories: string[]
}

const SYNC_TTL_MS = 24 * 60 * 60 * 1000
const SYNC_RETRY_MS = 30 * 60 * 1000
const MAX_AUTO_REFRESH = 3

/** 进程内正在刷新/已排队的项目，避免并发请求重复打 GitHub */
const refreshing = new Set<number>()
/** 进程内最近尝试刷新时间，兜底缓存列表里的旧 syncAttemptAt 造成的短时间内重复重试 */
const lastAttemptAt = new Map<number, number>()

function flag(v: number | boolean | undefined, fallback: number): number {
  if (v === undefined || v === null) return fallback
  return v === true || v === 1 ? 1 : 0
}

function cleanText(v: string | null | undefined): string | null {
  const t = (v ?? '').trim()
  return t ? t : null
}

function parseDate(v: string | null | undefined): Date | null {
  if (!v) return null
  const d = new Date(v)
  return Number.isNaN(d.getTime()) ? null : d
}

function normalizeTags(tags: string[] | undefined): string[] {
  if (!Array.isArray(tags)) return []
  const seen = new Set<string>()
  const out: string[] = []
  for (const raw of tags) {
    const t = String(raw ?? '').trim().slice(0, 30)
    if (!t || seen.has(t)) continue
    seen.add(t)
    out.push(t)
    if (out.length >= 10) break
  }
  return out
}

function normalizeAssets(input: WorkbenchAsset[] | undefined): WorkbenchAsset[] {
  if (!Array.isArray(input)) return []
  const seen = new Set<number>()
  const out: WorkbenchAsset[] = []
  for (const item of input) {
    const id = Number(item?.id)
    const name = String(item?.name ?? '').trim().slice(0, 255)
    const downloadUrl = String(item?.downloadUrl ?? '').trim()
    if (!Number.isFinite(id) || id <= 0 || !name || seen.has(id)) continue
    try {
      const u = new URL(downloadUrl)
      if (u.protocol !== 'https:' || u.hostname !== 'github.com') throw new Error('invalid host')
    } catch {
      throw new AppError(400, '下载资产地址不合法（仅支持 GitHub Release 资产）')
    }
    seen.add(id)
    out.push({
      id,
      name,
      size: Math.max(0, Math.trunc(Number(item?.size ?? 0)) || 0),
      contentType: String(item?.contentType ?? 'application/octet-stream').slice(0, 120) || 'application/octet-stream',
      downloadUrl,
    })
  }
  return out
}

function normalizeRepoMeta(input: WorkbenchRepoMeta | undefined): WorkbenchRepoMeta {
  const m = (input ?? {}) as Record<string, unknown>
  const str = (v: unknown) => (typeof v === 'string' ? v : '')
  return {
    fullName: str(m.fullName) || undefined,
    htmlUrl: str(m.htmlUrl) || undefined,
    avatarUrl: str(m.avatarUrl) || undefined,
    stars: Number.isFinite(Number(m.stars)) ? Number(m.stars) : 0,
    forks: Number.isFinite(Number(m.forks)) ? Number(m.forks) : 0,
    language: str(m.language) || null,
    license: str(m.license) || null,
    defaultBranch: str(m.defaultBranch) || 'main',
    archived: Boolean(m.archived),
    pushedAt: str(m.pushedAt) || null,
  }
}

function toPublicProject(row: WorkbenchProjectRow): PublicWorkbenchProject {
  const meta = normalizeRepoMeta(row.repoMeta)
  const assets = Array.isArray(row.assets) ? row.assets : []
  return {
    id: row.id,
    repo: row.repo,
    name: row.name,
    description: row.description ?? '',
    category: row.category ?? null,
    tags: Array.isArray(row.tags) ? row.tags : [],
    featured: row.featured === 1,
    sort: row.sort,
    downloadCount: row.downloadCount,
    release: row.releaseTag
      ? {
          tag: row.releaseTag,
          name: row.releaseName || row.releaseTag,
          publishedAt: row.releasePublishedAt,
          url: row.releaseUrl,
        }
      : null,
    assets: assets.map((a) => ({
      id: a.id,
      name: a.name,
      size: a.size ?? 0,
      contentType: a.contentType ?? 'application/octet-stream',
    })),
    source: row.includeSource === 1 ? { branch: row.branch || meta.defaultBranch || 'main' } : null,
    meta,
    syncedAt: row.syncedAt,
    updateTime: row.updateTime,
  }
}

export async function loadPublicWorkbench(): Promise<{
  data: PublicWorkbenchPayload
  refreshTargets: RefreshTarget[]
}> {
  const db = getDb()
  const rows = await db
    .select()
    .from(workbenchProject)
    .where(and(eq(workbenchProject.status, 1), eq(workbenchProject.isDeleted, 0)))
    .orderBy(desc(workbenchProject.featured), asc(workbenchProject.sort), desc(workbenchProject.id))

  const categorySet = new Set<string>()
  for (const row of rows) {
    if (row.category?.trim()) categorySet.add(row.category.trim())
  }
  const categories = Array.from(categorySet).sort((a, b) => a.localeCompare(b, 'zh-Hans-CN'))
  return {
    data: { projects: rows.map(toPublicProject), categories },
    refreshTargets: rows.map((row) => ({
      id: row.id,
      repo: row.repo,
      syncedAt: row.syncedAt,
      syncAttemptAt: row.syncAttemptAt,
    })),
  }
}

function pickStaleTargets(targets: RefreshTarget[]): RefreshTarget[] {
  const now = Date.now()
  return targets
    .filter((t) => {
      if (refreshing.has(t.id)) return false
      const synced = t.syncedAt ? new Date(t.syncedAt).getTime() : 0
      const attempted = Math.max(
        t.syncAttemptAt ? new Date(t.syncAttemptAt).getTime() : 0,
        lastAttemptAt.get(t.id) ?? 0,
      )
      const stale = !synced || now - synced > SYNC_TTL_MS
      const retryReady = !attempted || now - attempted > SYNC_RETRY_MS
      return stale && retryReady
    })
    .slice(0, MAX_AUTO_REFRESH)
}

/** 供路由在响应发出后（after）调用：静默刷新过期项目，失败不抛出 */
export async function runAutoRefresh(targets: RefreshTarget[]): Promise<void> {
  const stale = pickStaleTargets(targets)
  for (const target of stale) {
    if (refreshing.has(target.id)) continue
    refreshing.add(target.id)
    lastAttemptAt.set(target.id, Date.now())
    try {
      await refreshProjectRow(target.id, target.repo, false)
    } catch {
      // 失败已记录到 sync_error，等退避时间后再试
    } finally {
      refreshing.delete(target.id)
    }
  }
}

async function refreshProjectRow(id: number, repo: string, force: boolean): Promise<WorkbenchProjectRow | null> {
  const db = getDb()
  const now = new Date()
  try {
    const preview = await fetchRepoPreview(repo, { withBranches: false, force })
    const [row] = await db
      .select()
      .from(workbenchProject)
      .where(and(eq(workbenchProject.id, id), eq(workbenchProject.isDeleted, 0)))
      .limit(1)
    if (!row) return null

    const incoming = preview.release?.assets ?? []
    let assets: WorkbenchAsset[] = incoming
    let note: string | null = null
    if (row.assetMode === 'selected') {
      const prevNames = new Set((Array.isArray(row.assets) ? row.assets : []).map((a) => a.name))
      const matched = incoming.filter((a) => prevNames.has(a.name))
      if (matched.length > 0) {
        assets = matched
      } else if (incoming.length > 0) {
        assets = incoming
        note = '新版本资产文件名变化，已回退展示全部资产，请确认'
      } else {
        assets = []
      }
    }
    const release = preview.release
    const meta = normalizeRepoMeta(preview.meta)
    const [updated] = await db
      .update(workbenchProject)
      .set({
        repoMeta: meta,
        releaseTag: release?.tag ?? null,
        releaseName: release?.name ?? null,
        releasePublishedAt: parseDate(release?.publishedAt),
        releaseUrl: release?.url ?? null,
        assets,
        branch: row.branch?.trim() || meta.defaultBranch || 'main',
        syncedAt: now,
        syncAttemptAt: now,
        syncError: note,
        updateTime: now,
      })
      .where(eq(workbenchProject.id, id))
      .returning()
    clearCache('public:workbench')
    return updated ?? null
  } catch (error) {
    const message = (error instanceof AppError ? error.message : '同步 GitHub 信息失败').slice(0, 500)
    await db
      .update(workbenchProject)
      .set({ syncAttemptAt: now, syncError: message, updateTime: now })
      .where(eq(workbenchProject.id, id))
      .catch(() => {})
    throw error instanceof AppError ? error : new AppError(400, message)
  }
}

export async function pageAdminWorkbench(query: PageQuery, keyword?: string, status?: string) {
  const db = getDb()
  const conditions = [eq(workbenchProject.isDeleted, 0)]
  const kw = (keyword ?? '').trim()
  if (kw) {
    const like = `%${kw}%`
    conditions.push(
      or(
        ilike(workbenchProject.name, like),
        ilike(workbenchProject.repo, like),
        ilike(workbenchProject.category, like),
        ilike(workbenchProject.description, like),
      )!,
    )
  }
  if (status === '0' || status === '1') {
    conditions.push(eq(workbenchProject.status, Number(status)))
  }
  const where = and(...conditions)

  const [rows, totalRows, statRows] = await Promise.all([
    db
      .select()
      .from(workbenchProject)
      .where(where)
      .orderBy(desc(workbenchProject.featured), asc(workbenchProject.sort), desc(workbenchProject.id))
      .limit(query.size)
      .offset(query.offset),
    db.select({ value: count() }).from(workbenchProject).where(where),
    db
      .select({
        total: count(),
        enabled: sql<number>`count(*) filter (where ${workbenchProject.status} = 1)`,
        featured: sql<number>`count(*) filter (where ${workbenchProject.featured} = 1)`,
        downloads: sql<number>`coalesce(sum(${workbenchProject.downloadCount}), 0)`,
      })
      .from(workbenchProject)
      .where(eq(workbenchProject.isDeleted, 0)),
  ])
  const statRow = statRows[0]
  const stats = {
    total: Number(statRow?.total ?? 0),
    enabled: Number(statRow?.enabled ?? 0),
    featured: Number(statRow?.featured ?? 0),
    downloads: Number(statRow?.downloads ?? 0),
  }
  return {
    ...pageResult(rows, Number(totalRows[0]?.value ?? 0), query),
    stats,
  }
}

export async function createWorkbenchProject(input: WorkbenchProjectInput): Promise<WorkbenchProjectRow> {
  const db = getDb()
  const repo = parseRepoInput(input.repo)
  const [dup] = await db
    .select({ id: workbenchProject.id })
    .from(workbenchProject)
    .where(and(eq(workbenchProject.repo, repo), eq(workbenchProject.isDeleted, 0)))
    .limit(1)
  if (dup) throw new AppError(400, '该 GitHub 仓库已在工作台中')

  const meta = normalizeRepoMeta(input.repoMeta)
  const now = new Date()
  const hasPreview = Boolean(input.repoMeta && Object.keys(input.repoMeta).length)
  const [row] = await db
    .insert(workbenchProject)
    .values({
      repo,
      name: input.name.trim().slice(0, 100),
      description: cleanText(input.description),
      category: cleanText(input.category)?.slice(0, 50) ?? null,
      tags: normalizeTags(input.tags),
      branch: (input.branch ?? '').trim().slice(0, 100) || meta.defaultBranch || 'main',
      includeSource: flag(input.includeSource, 1),
      assetMode: input.assetMode === 'selected' ? 'selected' : 'all',
      assets: normalizeAssets(input.assets),
      featured: flag(input.featured, 0),
      sort: Number.isFinite(Number(input.sort)) ? Math.trunc(Number(input.sort)) : 0,
      status: flag(input.status, 1),
      releaseTag: cleanText(input.releaseTag),
      releaseName: cleanText(input.releaseName),
      releasePublishedAt: parseDate(input.releasePublishedAt),
      releaseUrl: cleanText(input.releaseUrl),
      repoMeta: meta,
      syncedAt: hasPreview ? now : null,
      syncAttemptAt: hasPreview ? now : null,
      syncError: null,
    })
    .returning()
  clearCache('public:workbench')
  return row
}

export async function updateWorkbenchProject(input: WorkbenchProjectInput): Promise<WorkbenchProjectRow> {
  const id = Number(input.id)
  if (!Number.isInteger(id) || id <= 0) throw new AppError(400, '项目 ID 不合法')
  const db = getDb()
  const [existing] = await db
    .select()
    .from(workbenchProject)
    .where(and(eq(workbenchProject.id, id), eq(workbenchProject.isDeleted, 0)))
    .limit(1)
  if (!existing) throw new AppError(404, '工作台项目不存在')

  const repo = parseRepoInput(input.repo)
  if (repo !== existing.repo) {
    const [dup] = await db
      .select({ id: workbenchProject.id })
      .from(workbenchProject)
      .where(and(eq(workbenchProject.repo, repo), eq(workbenchProject.isDeleted, 0)))
      .limit(1)
    if (dup && dup.id !== id) throw new AppError(400, '该 GitHub 仓库已在工作台中')
  }

  const meta = input.repoMeta !== undefined ? normalizeRepoMeta(input.repoMeta) : existing.repoMeta
  const now = new Date()
  const syncDataChanged = input.repoMeta !== undefined || input.releaseTag !== undefined
  const [updated] = await db
    .update(workbenchProject)
    .set({
      repo,
      name: input.name.trim().slice(0, 100),
      description: input.description !== undefined ? cleanText(input.description) : existing.description,
      category:
        input.category !== undefined ? (cleanText(input.category)?.slice(0, 50) ?? null) : existing.category,
      tags: input.tags !== undefined ? normalizeTags(input.tags) : existing.tags,
      branch:
        input.branch !== undefined
          ? (input.branch ?? '').trim().slice(0, 100) || meta.defaultBranch || 'main'
          : existing.branch,
      includeSource: flag(input.includeSource, existing.includeSource),
      assetMode: input.assetMode !== undefined ? (input.assetMode === 'selected' ? 'selected' : 'all') : existing.assetMode,
      assets: input.assets !== undefined ? normalizeAssets(input.assets) : existing.assets,
      featured: flag(input.featured, existing.featured),
      sort: input.sort !== undefined && Number.isFinite(Number(input.sort)) ? Math.trunc(Number(input.sort)) : existing.sort,
      status: flag(input.status, existing.status),
      releaseTag: input.releaseTag !== undefined ? cleanText(input.releaseTag) : existing.releaseTag,
      releaseName: input.releaseName !== undefined ? cleanText(input.releaseName) : existing.releaseName,
      releasePublishedAt:
        input.releasePublishedAt !== undefined
          ? parseDate(input.releasePublishedAt)
          : existing.releasePublishedAt,
      releaseUrl: input.releaseUrl !== undefined ? cleanText(input.releaseUrl) : existing.releaseUrl,
      repoMeta: meta,
      ...(syncDataChanged
        ? { syncedAt: now, syncAttemptAt: now, syncError: null }
        : {}),
      updateTime: now,
    })
    .where(eq(workbenchProject.id, id))
    .returning()
  clearCache('public:workbench')
  return updated
}

export async function deleteWorkbenchProject(id: number): Promise<void> {
  if (!Number.isInteger(id) || id <= 0) throw new AppError(400, '项目 ID 不合法')
  const db = getDb()
  const [existing] = await db
    .select({ id: workbenchProject.id })
    .from(workbenchProject)
    .where(and(eq(workbenchProject.id, id), eq(workbenchProject.isDeleted, 0)))
    .limit(1)
  if (!existing) throw new AppError(404, '工作台项目不存在')
  await db
    .update(workbenchProject)
    .set({ isDeleted: 1, updateTime: new Date() })
    .where(eq(workbenchProject.id, id))
  clearCache('public:workbench')
}

export async function syncWorkbenchProject(id: number): Promise<WorkbenchProjectRow> {
  if (!Number.isInteger(id) || id <= 0) throw new AppError(400, '项目 ID 不合法')
  const db = getDb()
  const [existing] = await db
    .select({ id: workbenchProject.id, repo: workbenchProject.repo })
    .from(workbenchProject)
    .where(and(eq(workbenchProject.id, id), eq(workbenchProject.isDeleted, 0)))
    .limit(1)
  if (!existing) throw new AppError(404, '工作台项目不存在')
  const updated = await refreshProjectRow(existing.id, existing.repo, true)
  if (!updated) throw new AppError(404, '工作台项目不存在')
  return updated
}
