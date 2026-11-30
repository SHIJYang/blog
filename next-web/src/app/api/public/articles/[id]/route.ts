import { connection } from 'next/server'
import { handle, ok, AppError } from '@/server/http/result'
import { getPublicArticleDetail } from '@/server/services/articles'

export async function GET(_request: Request, { params }: { params: Promise<{ id: string }> }) {
  await connection()

  return handle(async () => {
    const { id } = await params
    const articleId = Number(id)
    if (!Number.isInteger(articleId)) {
      throw new AppError(400, '文章 ID 不合法')
    }

    const detail = await getPublicArticleDetail(articleId)
    return ok(detail, '操作成功', { headers: { 'Cache-Control': 'no-store' } })
  })
}
