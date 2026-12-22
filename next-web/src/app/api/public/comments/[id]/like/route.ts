import { connection } from 'next/server'
import { handle, ok, AppError } from '@/server/http/result'
import { getAuthUser } from '@/server/http/auth'
import { hitLimit } from '@/server/http/rate-limit'
import { commentVisitorKey, toggleCommentLike } from '@/server/services/comments'

function clientIp(request: Request) {
  const forwarded = request.headers.get('x-forwarded-for')
  if (forwarded) return forwarded.split(',')[0].trim()
  return request.headers.get('x-real-ip') ?? undefined
}

/** 点赞 / 取消点赞（同一访客幂等切换），返回 { liked, likes } */
export async function POST(request: Request, { params }: { params: Promise<{ id: string }> }) {
  await connection()

  return handle(async () => {
    const { id } = await params
    const commentId = Number(id)
    if (!Number.isInteger(commentId) || commentId <= 0) {
      throw new AppError(400, '评论 ID 不合法')
    }

    const user = await getAuthUser(request)
    const visitorKey = commentVisitorKey(user, clientIp(request) ?? null)
    const limit = hitLimit(`comment-like:${visitorKey}`, 30, 60_000)
    if (!limit.ok) {
      throw new AppError(429, `操作过于频繁，请 ${limit.retryAfterSec} 秒后再试`)
    }

    const result = await toggleCommentLike(commentId, visitorKey)
    return ok(result, result.liked ? '已点赞' : '已取消点赞')
  })
}
