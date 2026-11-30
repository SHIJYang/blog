import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parsePage } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import { deleteComment, pageComments, updateCommentStatus } from '@/server/services/admin'

const statusSchema = z.number().int().min(0).max(2, '评论状态不合法')

type RouteContext = { params: Promise<{ segments?: string[] }> }

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    await params
    const url = new URL(request.url)
    const articleIdRaw = url.searchParams.get('articleId')
    const statusRaw = url.searchParams.get('status')

    const data = await pageComments(parsePage(url), {
      articleId: articleIdRaw ? Number(articleIdRaw) : undefined,
      status: statusRaw ? Number(statusRaw) : undefined,
      keyword: url.searchParams.get('keyword') ?? undefined,
    })
    return ok(data)
  })
}

export async function PUT(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments } = await params
    const id = Number(segments?.[0])
    if (!Number.isInteger(id) || segments?.[1] !== 'status') {
      throw new AppError(400, '请求路径不合法')
    }

    const url = new URL(request.url)
    const parsed = statusSchema.safeParse(Number(url.searchParams.get('status')))
    if (!parsed.success) {
      throw new AppError(400, parsed.error.issues[0]?.message ?? '评论状态不合法')
    }

    await updateCommentStatus(id, parsed.data)
    return ok('评论状态成功更新')
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments } = await params
    const id = Number(segments?.[0])
    if (!Number.isInteger(id)) throw new AppError(400, '评论 ID 不合法')
    await deleteComment(id)
    return ok('评论成功删除')
  })
}
