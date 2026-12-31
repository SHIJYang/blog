import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import { fetchRepoPreview } from '@/server/services/workbench/github'
import {
  createWorkbenchProject,
  deleteWorkbenchProject,
  pageAdminWorkbench,
  syncWorkbenchProject,
  updateWorkbenchProject,
} from '@/server/services/workbench/projects'
import {
  getWorkbenchSettings,
  saveWorkbenchSettings,
} from '@/server/services/workbench/settings'
import type { WorkbenchProjectInput } from '@/server/services/workbench/types'

type RouteContext = { params: Promise<{ segments?: string[] }> }

const assetSchema = z.object({
  id: z.number().int().positive(),
  name: z.string().trim().min(1, '资产名称不能为空').max(255),
  size: z.number().int().nonnegative().optional(),
  contentType: z.string().max(120).optional(),
  downloadUrl: z.string().trim().min(1).max(1000),
})

const flagSchema = z.union([z.boolean(), z.number().int().min(0).max(1)])

const projectSchema = z.object({
  id: z.number().int().positive().nullable().optional(),
  repo: z.string().trim().min(1, '请填写 GitHub 仓库').max(200, '仓库地址过长'),
  name: z.string().trim().min(1, '请填写展示名称').max(100, '展示名称过长'),
  description: z.string().max(2000, '简介过长').nullable().optional(),
  category: z.string().trim().max(50, '分类过长').nullable().optional(),
  tags: z.array(z.string().trim().min(1).max(30)).max(20).optional(),
  branch: z.string().trim().max(100).optional(),
  includeSource: flagSchema.optional(),
  assetMode: z.enum(['all', 'selected']).optional(),
  assets: z.array(assetSchema).max(100).optional(),
  featured: flagSchema.optional(),
  sort: z.number().int().min(-999999).max(999999).optional(),
  status: flagSchema.optional(),
  releaseTag: z.string().max(100).nullable().optional(),
  releaseName: z.string().max(200).nullable().optional(),
  releasePublishedAt: z.string().nullable().optional(),
  releaseUrl: z.string().max(500).nullable().optional(),
  repoMeta: z.record(z.string(), z.unknown()).optional(),
})

const settingsSchema = z.object({
  githubToken: z.string().max(500).nullable().optional(),
  downloadPrefix: z.string().max(500).optional(),
  downloadMode: z.enum(['redirect', 'proxy']).optional(),
})

function toProjectInput(body: z.infer<typeof projectSchema>): WorkbenchProjectInput {
  return {
    ...body,
    assets: body.assets?.map((asset) => ({
      id: asset.id,
      name: asset.name,
      size: asset.size ?? 0,
      contentType: asset.contentType ?? 'application/octet-stream',
      downloadUrl: asset.downloadUrl,
    })),
    repoMeta: body.repoMeta as WorkbenchProjectInput['repoMeta'],
  }
}

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params
    const url = new URL(request.url)
    const sub = segments[0]

    if (!sub) {
      const data = await pageAdminWorkbench(
        parsePage(url),
        url.searchParams.get('keyword') ?? undefined,
        url.searchParams.get('status') ?? undefined,
      )
      return ok(data)
    }
    if (sub === 'settings') {
      return ok(await getWorkbenchSettings())
    }
    if (sub === 'github') {
      const repo = url.searchParams.get('repo') ?? ''
      if (!repo.trim()) throw new AppError(400, '请填写 GitHub 仓库')
      return ok(await fetchRepoPreview(repo, { withBranches: true }))
    }
    throw new AppError(404, '接口不存在')
  })
}

export async function POST(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params
    const sub = segments[0]

    if (sub && segments[1] === 'sync') {
      const id = Number(sub)
      if (!Number.isInteger(id) || id <= 0) throw new AppError(400, '项目 ID 不合法')
      const project = await syncWorkbenchProject(id)
      return ok(project, '已同步最新 Release')
    }
    if (sub) throw new AppError(404, '接口不存在')

    const body = await parseJsonBody(request, projectSchema)
    const project = await createWorkbenchProject(toProjectInput(body))
    return ok(project, '工作台项目已创建')
  })
}

export async function PUT(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params
    const sub = segments[0]

    if (sub === 'settings') {
      const body = await parseJsonBody(request, settingsSchema)
      return ok(await saveWorkbenchSettings(body), '设置已保存')
    }
    if (sub) throw new AppError(404, '接口不存在')

    const body = await parseJsonBody(request, projectSchema)
    const project = await updateWorkbenchProject(toProjectInput(body))
    return ok(project, '工作台项目已更新')
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params
    const id = Number(segments[0])
    if (!Number.isInteger(id) || id <= 0) throw new AppError(400, '项目 ID 不合法')
    await deleteWorkbenchProject(id)
    return ok('工作台项目已删除')
  })
}
