import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import {
  deleteCategory,
  pageCategories,
  saveCategory,
  updateCategory,
} from '@/server/services/admin'

const categorySchema = z.object({
  id: z.number().int().positive().nullable().optional(),
  name: z.string().trim().min(1, '分类名称不能为空').max(50, '分类名称过长'),
  description: z.string().max(255).nullable().optional(),
})

type RouteContext = { params: Promise<{ segments?: string[] }> }

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    await params
    const url = new URL(request.url)
    const data = await pageCategories(parsePage(url), url.searchParams.get('keyword') ?? undefined)
    return ok(data)
  })
}

export async function POST(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const body = await parseJsonBody(request, categorySchema)
    await saveCategory(body)
    return ok('分类创建成功')
  })
}

export async function PUT(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const body = await parseJsonBody(request, categorySchema)
    await updateCategory(body)
    return ok('分类更新成功')
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const { segments } = await params
    const id = Number(segments?.[0])
    if (!Number.isInteger(id)) throw new AppError(400, '分类 ID 不合法')
    await deleteCategory(id)
    return ok('分类删除成功')
  })
}
