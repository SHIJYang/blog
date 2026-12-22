import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { getAuthUser } from '@/server/http/auth'
import { commentVisitorKey, createComment, listCommentPage } from '@/server/services/comments'

const createSchema = z.object({
  articleId: z.number().int().positive('文章ID不能为空'),
  nickname: z.string().max(50).optional(),
  email: z.string().max(100).optional(),
  website: z.string().max(255).optional(),
  content: z.string().trim().min(1, '评论内容不能为空'),
  parentId: z.number().int().positive().optional(),
})

function clientIp(request: Request) {
  const forwarded = request.headers.get('x-forwarded-for')
  if (forwarded) return forwarded.split(',')[0].trim()
  return request.headers.get('x-real-ip') ?? undefined
}

export async function GET(request: Request) {
  await connection()

  return handle(async () => {
    const url = new URL(request.url)
    const articleId = Number(url.searchParams.get('articleId'))
    if (!Number.isInteger(articleId) || articleId <= 0) {
      throw new AppError(400, 'articleId 参数不合法')
    }

    const user = await getAuthUser(request)
    const data = await listCommentPage(
      articleId,
      parsePage(url),
      commentVisitorKey(user, clientIp(request) ?? null),
    )
    return ok(data)
  })
}

export async function POST(request: Request) {
  return handle(async () => {
    const body = await parseJsonBody(request, createSchema)

    if (body.email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(body.email)) {
      throw new AppError(400, '邮箱格式不正确')
    }

    const user = await getAuthUser(request)
    await createComment(
      {
        articleId: body.articleId,
        nickname: body.nickname,
        email: body.email,
        website: body.website,
        content: body.content,
        parentId: body.parentId,
        ipAddress: clientIp(request),
      },
      user,
    )

    return ok('评论成功发表')
  })
}
