import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import { deleteLink, pageLinks, saveLink, updateLink } from '@/server/services/admin'

const linkSchema = z.object({
  id: z.number().int().positive().nullable().optional(),
  name: z.string().trim().min(1, '友链名称不能为空').max(100, '名称过长'),
  url: z.string().trim().min(1, '友链地址不能为空').max(255, '地址过长'),
  logo: z.string().max(255).nullable().optional(),
  description: z.string().max(255).nullable().optional(),
  sort: z.number().int().nullable().optional(),
  status: z.number().int().min(0).max(1).nullable().optional(),
})

type RouteContext = { params: Promise<{ segments?: string[] }> }

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    await params
    const url = new URL(request.url)
    const data = await pageLinks(parsePage(url), url.searchParams.get('keyword') ?? undefined)
    return ok(data)
  })
}

export async function POST(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const body = await parseJsonBody(request, linkSchema)
    await saveLink(body)
    return ok('友情链接创建成功')
  })
}

export async function PUT(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const body = await parseJsonBody(request, linkSchema)
    await updateLink(body)
    return ok('友情链接更新成功')
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments } = await params
    const id = Number(segments?.[0])
    if (!Number.isInteger(id)) throw new AppError(400, '友链 ID 不合法')
    await deleteLink(id)
    return ok('友情链接删除成功')
  })
}
