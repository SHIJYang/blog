import { and, eq, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { workbenchProject } from '../../db/schema'
import { clearCache } from '../../cache'
import { AppError } from '../../http/result'
import { getDownloadMode, getDownloadPrefix, getGithubToken } from './settings'
import type { WorkbenchAsset } from './types'

export type UpstreamCandidate = {
  url: string
  headers: Record<string, string>
}

export type DownloadTarget = {
  /** 浏览器直连模式下 302 跳转的目标地址 */
  redirectUrl: string
  candidates: UpstreamCandidate[]
  filename: string
  contentType?: string
}

function applyPrefix(url: string, prefix: string): string {
  if (!prefix) return url
  if (prefix.includes('{url}')) return prefix.replaceAll('{url}', url)
  return `${prefix.replace(/\/+$/, '')}/${url}`
}

function encodeBranch(branch: string): string {
  return branch
    .split('/')
    .filter(Boolean)
    .map(encodeURIComponent)
    .join('/')
}

export async function resolveDownload(projectId: number, assetKey: string): Promise<DownloadTarget> {
  const db = getDb()
  const [project] = await db
    .select()
    .from(workbenchProject)
    .where(
      and(
        eq(workbenchProject.id, projectId),
        eq(workbenchProject.status, 1),
        eq(workbenchProject.isDeleted, 0),
      ),
    )
    .limit(1)
  if (!project) throw new AppError(404, '项目不存在或已下架')

  const prefix = await getDownloadPrefix()
  const token = await getGithubToken()

  if (assetKey === 'source-zip' || assetKey === 'source-tar') {
    if (project.includeSource !== 1) throw new AppError(404, '该项目未提供源码包下载')
    const meta = (project.repoMeta ?? {}) as Record<string, unknown>
    const branch = (project.branch || String(meta.defaultBranch ?? '') || 'main').trim()
    const branchPath = encodeBranch(branch)
    const ext = assetKey === 'source-zip' ? 'zip' : 'tar.gz'
    const repoName = project.repo.split('/')[1] || 'source'
    const githubUrl = `https://github.com/${project.repo}/archive/refs/heads/${branchPath}.${ext}`
    const codeloadUrl = `https://codeload.github.com/${project.repo}/${ext}/refs/heads/${branchPath}`
    const candidates: UpstreamCandidate[] = prefix
      ? [
          { url: applyPrefix(githubUrl, prefix), headers: { 'User-Agent': 'blog-workbench' } },
          { url: codeloadUrl, headers: { 'User-Agent': 'blog-workbench' } },
        ]
      : [
          { url: codeloadUrl, headers: { 'User-Agent': 'blog-workbench' } },
          { url: githubUrl, headers: { 'User-Agent': 'blog-workbench' } },
        ]
    return {
      // 直连模式：无前缀时走 codeload（少一次重定向），有前缀时走镜像加速
      redirectUrl: prefix ? applyPrefix(githubUrl, prefix) : codeloadUrl,
      candidates,
      filename: `${repoName}-${branch.replace(/\//g, '-')}.${ext}`,
    }
  }

  const assets = Array.isArray(project.assets) ? (project.assets as WorkbenchAsset[]) : []
  const asset = assets.find((a) => String(a.id) === assetKey)
  if (!asset) throw new AppError(404, '下载项不存在或已更新，请刷新页面后重试')

  // Release 资产优先走 GitHub API 资产端点（避免 github.com 主站不可达/重定向不稳定），
  // 若 API 限流或失败再回退到 browser_download_url；配置了下载前缀时则优先走前缀镜像。
  const apiUrl = `https://api.github.com/repos/${project.repo}/releases/assets/${asset.id}`
  const apiHeaders: Record<string, string> = {
    Accept: 'application/octet-stream',
    'User-Agent': 'blog-workbench',
    'X-GitHub-Api-Version': '2022-11-28',
    ...(token ? { Authorization: `Bearer ${token}` } : {}),
  }
  const browserHeaders: Record<string, string> = {
    'User-Agent': 'blog-workbench',
    ...(asset.contentType ? { Accept: asset.contentType } : {}),
  }
  const apiCandidate: UpstreamCandidate = { url: apiUrl, headers: apiHeaders }
  const directBrowserCandidate: UpstreamCandidate = {
    url: asset.downloadUrl,
    headers: browserHeaders,
  }
  const candidates: UpstreamCandidate[] = prefix
    ? [
        { url: applyPrefix(asset.downloadUrl, prefix), headers: browserHeaders },
        apiCandidate,
        directBrowserCandidate,
      ]
    : [apiCandidate, directBrowserCandidate]

  return {
    redirectUrl: prefix ? applyPrefix(asset.downloadUrl, prefix) : asset.downloadUrl,
    candidates,
    filename: asset.name,
    contentType: asset.contentType,
  }
}

async function fetchCandidate(candidate: UpstreamCandidate): Promise<Response> {
  // 仅对建立连接/等待响应头设超时，拿到响应后清除定时器，避免大文件下载被中断
  const controller = new AbortController()
  const timer = setTimeout(() => controller.abort(), 20000)
  try {
    return await fetch(candidate.url, {
      redirect: 'follow',
      cache: 'no-store',
      headers: candidate.headers,
      signal: controller.signal,
    })
  } finally {
    clearTimeout(timer)
  }
}

async function incrementDownloadCount(projectId: number): Promise<void> {
  try {
    const db = getDb()
    await db
      .update(workbenchProject)
      .set({ downloadCount: sql`${workbenchProject.downloadCount} + 1` })
      .where(eq(workbenchProject.id, projectId))
    clearCache('public:workbench')
  } catch {
    // 计数失败不影响下载
  }
}

export async function handleWorkbenchDownload(projectId: number, assetKey: string): Promise<Response> {
  const target = await resolveDownload(projectId, assetKey)
  const mode = await getDownloadMode()

  if (mode === 'redirect') {
    await incrementDownloadCount(projectId)
    return new Response(null, {
      status: 302,
      headers: {
        Location: target.redirectUrl,
        'Cache-Control': 'no-store',
      },
    })
  }

  let upstream: Response | null = null
  let lastStatus = 0
  let lastError: unknown = null

  for (const candidate of target.candidates) {
    try {
      const res = await fetchCandidate(candidate)
      if (res.ok && res.body) {
        upstream = res
        break
      }
      lastStatus = res.status
      // 释放失败响应体
      try {
        await res.body?.cancel()
      } catch {
        // ignore
      }
    } catch (error) {
      lastError = error
    }
  }

  if (!upstream || !upstream.body) {
    if (lastStatus === 404) {
      throw new AppError(404, 'GitHub 上的该文件已不存在（发布者可能删除了资产）')
    }
    if (lastStatus === 403 || lastStatus === 429) {
      throw new AppError(400, '下载源暂时受限，请稍后重试')
    }
    if (lastStatus >= 400) {
      throw new AppError(400, `下载源返回异常状态（${lastStatus}），请稍后重试`)
    }
    throw new AppError(
      400,
      lastError ? '下载源连接失败，请稍后重试' : '下载源暂时不可用，请稍后重试',
    )
  }

  await incrementDownloadCount(projectId)

  const filename = target.filename || 'download'
  const asciiName = filename.replace(/[^\x20-\x7e]/g, '_').replace(/["\\]/g, '_')
  const headers = new Headers()
  headers.set(
    'Content-Type',
    target.contentType || upstream.headers.get('content-type') || 'application/octet-stream',
  )
  const length = upstream.headers.get('content-length')
  if (length && !upstream.headers.get('content-encoding')) {
    headers.set('Content-Length', length)
  }
  headers.set(
    'Content-Disposition',
    `attachment; filename="${asciiName}"; filename*=UTF-8''${encodeURIComponent(filename)}`,
  )
  headers.set('Cache-Control', 'no-store')
  return new Response(upstream.body, { status: 200, headers })
}
