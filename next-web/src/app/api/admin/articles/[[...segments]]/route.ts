import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import {
  deleteArticle,
  getArticleDetail,
  queryArticlePage,
  saveArticle,
  updateArticle,
} from '@/server/services/admin'

// 表单「新增」时会把没用到的字段以 null 提交（如 id: null），
// 所以可选项一律 nullable()：null 与 undefined 同义，都表示"未填"。
const articleSchema = z.object({
  id: z.number().int().positive().nullable().optional(),
  title: z.string().trim().min(1, '文章标题不能为空').max(150, '标题过长'),
  content: z.string().min(1, '文章内容不能为空'),
  summary: z.string().max(500, '摘要过长').nullable().optional(),
  coverImage: z.string().max(255).nullable().optional(),
  status: z.number().int().min(0).max(2, '文章状态不合法'),
  allowComment: z.number().int().min(0).max(1).nullable().optional(),
  categoryIds: z.array(z.number().int().positive()).nullable().optional(),
  tagIds: z.array(z.number().int().positive()).nullable().optional(),
})

type RouteContext = { params: Promise<{ segments?: string[] }> }

function optionalInt(raw: string | null, name: string) {
  if (raw === null || raw === '') return undefined
  const value = Number(raw)
  if (!Number.isInteger(value)) throw new AppError(400, `${name} 参数不合法`)
  return value
}

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const { segments } = await params

    if (segments?.[0] && segments[0] !== 'page') {
      const id = Number(segments[0])
      if (!Number.isInteger(id)) throw new AppError(400, '文章 ID 不合法')
      return ok(await getArticleDetail(id, false))
    }

    const url = new URL(request.url)
    const page = parsePage(url)
    const data = await queryArticlePage({
      ...page,
      status: optionalInt(url.searchParams.get('status'), 'status'),
      categoryId: optionalInt(url.searchParams.get('categoryId'), 'categoryId'),
      tagId: optionalInt(url.searchParams.get('tagId'), 'tagId'),
      keyword: url.searchParams.get('keyword')?.trim() || undefined,
    })
    return ok(data)
  })
}

export async function POST(request: Request) {
  return handle(async () => {
    const user = await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const body = await parseJsonBody(request, articleSchema)
    await saveArticle(body, user)
    return ok('文章保存成功')
  })
}

export async function PUT(request: Request) {
  return handle(async () => {
    const user = await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const body = await parseJsonBody(request, articleSchema)
    await updateArticle(body, user)
    return ok('文章更新成功')
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN', 'AUTHOR'])
    const { segments } = await params
    const id = Number(segments?.[0])
    if (!Number.isInteger(id)) throw new AppError(400, '文章 ID 不合法')
    await deleteArticle(id)
    return ok('文章删除成功')
  })
}
