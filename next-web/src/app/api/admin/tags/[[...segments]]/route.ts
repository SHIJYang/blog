import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import { deleteTag, pageTags, saveTag, updateTag } from '@/server/services/admin'

const tagSchema = z.object({
  id: z.number().int().positive().nullable().optional(),
  name: z.string().trim().min(1, '标签名称不能为空').max(50, '标签名称过长'),
})

type RouteContext = { params: Promise<{ segments?: string[] }> }

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    await params
    const url = new URL(request.url)
    const data = await pageTags(parsePage(url), url.searchParams.get('keyword') ?? undefined)
    return ok(data)
  })
}

export async function POST(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const body = await parseJsonBody(request, tagSchema)
    await saveTag(body)
    return ok('标签创建成功')
  })
}

export async function PUT(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const body = await parseJsonBody(request, tagSchema)
    await updateTag(body)
    return ok('标签更新成功')
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const { segments } = await params
    const id = Number(segments?.[0])
    if (!Number.isInteger(id)) throw new AppError(400, '标签 ID 不合法')
    await deleteTag(id)
    return ok('标签删除成功')
  })
}
