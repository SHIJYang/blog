import { AppError } from '../../http/result'
import { getGithubToken } from './settings'
import type { GithubPreview, WorkbenchAsset, WorkbenchRelease, WorkbenchRepoMeta } from './types'

const API_BASE = 'https://api.github.com'
const USER_AGENT = 'blog-workbench'
const REQUEST_TIMEOUT_MS = 12000
const PREVIEW_TTL_MS = 5 * 60 * 1000
const PREVIEW_CACHE_MAX = 120

type CacheEntry = { expiresAt: number; value: GithubPreview }
const previewCache = new Map<string, CacheEntry>()

function readCache(key: string): GithubPreview | null {
  const hit = previewCache.get(key)
  if (!hit) return null
  if (hit.expiresAt <= Date.now()) {
    previewCache.delete(key)
    return null
  }
  return hit.value
}

function writeCache(key: string, value: GithubPreview) {
  if (previewCache.size >= PREVIEW_CACHE_MAX) {
    const oldest = previewCache.keys().next().value
    if (oldest !== undefined) previewCache.delete(oldest)
  }
  previewCache.set(key, { expiresAt: Date.now() + PREVIEW_TTL_MS, value })
}

/** 接受 owner/repo、github.com/owner/repo 或完整 GitHub 仓库链接，统一返回小写 owner/repo */
export function parseRepoInput(input: string): string {
  let s = String(input ?? '').trim()
  s = s.replace(/^https?:\/\/(www\.)?github\.com\//i, '')
  s = s.replace(/^(www\.)?github\.com\//i, '')
  s = s.split(/[?#]/)[0] ?? ''
  s = s.replace(/\/+$/, '').replace(/\.git$/i, '')
  const parts = s.split('/').filter(Boolean)
  if (parts.length !== 2) {
    throw new AppError(400, '仓库格式应为 owner/repo 或 GitHub 仓库地址')
  }
  const [owner, name] = parts
  const valid = /^[A-Za-z0-9_.-]+$/
  if (!valid.test(owner) || !valid.test(name) || ['.', '..'].includes(owner) || ['.', '..'].includes(name)) {
    throw new AppError(400, 'GitHub 仓库名不合法')
  }
  return `${owner}/${name}`.toLowerCase()
}

type GithubResult =
  | { ok: true; data: unknown }
  | { ok: false; notFound: boolean }

async function githubGet(path: string, token: string): Promise<GithubResult> {
  let res: Response
  try {
    res = await fetch(`${API_BASE}${path}`, {
      headers: {
        Accept: 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        'User-Agent': USER_AGENT,
        ...(token ? { Authorization: `Bearer ${token}` } : {}),
      },
      signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS),
      cache: 'no-store',
    })
  } catch {
    throw new AppError(400, '连接 GitHub 超时，请检查服务器网络或稍后重试')
  }
  if (res.status === 404) return { ok: false, notFound: true }
  if (res.status === 403 || res.status === 429) {
    const remaining = res.headers.get('x-ratelimit-remaining')
    if (remaining === '0' || res.status === 429) {
      throw new AppError(400, 'GitHub API 请求已达频率上限，请在「GitHub 设置」配置 Token 后重试')
    }
    throw new AppError(400, 'GitHub API 暂时拒绝访问，请稍后重试')
  }
  if (!res.ok) {
    throw new AppError(400, `GitHub API 请求失败（${res.status}）`)
  }
  try {
    return { ok: true, data: await res.json() }
  } catch {
    throw new AppError(400, 'GitHub API 返回了无法解析的内容')
  }
}

function mapAsset(raw: Record<string, unknown>): WorkbenchAsset | null {
  const id = Number(raw.id)
  const name = String(raw.name ?? '').trim()
  const downloadUrl = String(raw.browser_download_url ?? '').trim()
  if (!Number.isFinite(id) || id <= 0 || !name || !downloadUrl) return null
  try {
    const u = new URL(downloadUrl)
    if (u.protocol !== 'https:' || u.hostname !== 'github.com') return null
  } catch {
    return null
  }
  return {
    id,
    name,
    size: Number(raw.size ?? 0) || 0,
    contentType: String(raw.content_type ?? 'application/octet-stream'),
    downloadUrl,
  }
}

function mapRelease(raw: Record<string, unknown>): WorkbenchRelease {
  const rawAssets = Array.isArray(raw.assets) ? (raw.assets as Record<string, unknown>[]) : []
  const assets = rawAssets
    .map((item) => mapAsset(item))
    .filter((item): item is WorkbenchAsset => Boolean(item))
  const tag = String(raw.tag_name ?? '').trim()
  return {
    tag,
    name: String(raw.name ?? '').trim() || tag,
    publishedAt: (raw.published_at as string | null) ?? (raw.created_at as string | null) ?? null,
    url: (raw.html_url as string | null) ?? null,
    assets,
  }
}

export async function fetchRepoPreview(
  input: string,
  options: { withBranches?: boolean; force?: boolean } = {},
): Promise<GithubPreview> {
  const repo = parseRepoInput(input)
  const cacheKey = `${repo}:${options.withBranches ? '1' : '0'}`
  if (!options.force) {
    const cachedPreview = readCache(cacheKey)
    if (cachedPreview) return cachedPreview
  }

  const token = await getGithubToken()
  const repoRes = await githubGet(`/repos/${repo}`, token)
  if (!repoRes.ok) {
    throw new AppError(400, '未找到该 GitHub 仓库（需为公开仓库，请检查 owner/repo 拼写）')
  }
  const data = repoRes.data as Record<string, unknown>
  const fullName = String(data.full_name ?? repo)
  const owner = (data.owner ?? {}) as Record<string, unknown>
  const licenseRaw = data.license as Record<string, unknown> | null | undefined
  const defaultBranch = String(data.default_branch ?? 'main') || 'main'

  const meta: WorkbenchRepoMeta = {
    fullName,
    htmlUrl: (data.html_url as string | null) ?? `https://github.com/${fullName}`,
    avatarUrl: (owner.avatar_url as string | null) ?? '',
    stars: Number(data.stargazers_count ?? 0) || 0,
    forks: Number(data.forks_count ?? 0) || 0,
    language: (data.language as string | null) ?? null,
    license:
      (licenseRaw?.spdx_id as string | null) ??
      (licenseRaw?.name as string | null) ??
      null,
    defaultBranch,
    archived: Boolean(data.archived),
    pushedAt: (data.pushed_at as string | null) ?? null,
  }

  let release: WorkbenchRelease | null = null
  const releaseRes = await githubGet(`/repos/${fullName}/releases/latest`, token)
  if (releaseRes.ok) {
    release = mapRelease(releaseRes.data as Record<string, unknown>)
  }

  let branches: string[] = []
  if (options.withBranches) {
    try {
      const branchRes = await githubGet(`/repos/${fullName}/branches?per_page=100`, token)
      if (branchRes.ok && Array.isArray(branchRes.data)) {
        branches = (branchRes.data as Record<string, unknown>[])
          .map((b) => String(b.name ?? '').trim())
          .filter(Boolean)
      }
    } catch {
      // 分支列表失败不影响仓库与 Release 预览，回退默认分支
    }
  }
  if (!branches.length) branches = [defaultBranch]

  const preview: GithubPreview = {
    repo,
    fullName,
    name: String(data.name ?? ''),
    description: String(data.description ?? ''),
    meta,
    release,
    branches,
    fetchedAt: new Date().toISOString(),
  }
  writeCache(cacheKey, preview)
  return preview
}
