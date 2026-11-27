import { connection } from 'next/server'
import { handle, ok, AppError } from '@/server/http/result'
import { parsePage } from '@/server/http/pagination'
import { listPublicArticlePage } from '@/server/services/articles'
import { PUBLIC_CACHE_HEADERS } from '@/server/cache'

function optionalId(raw: string | null, name: string) {
  if (raw === null || raw === '') return undefined
  const value = Number(raw)
  if (!Number.isInteger(value)) {
    throw new AppError(400, `${name} 参数不合法`)
  }
  return value
}

export async function GET(request: Request) {
  // 明确声明为请求期渲染，避免构建阶段尝试预渲染并访问数据库
  await connection()

  return handle(async () => {
    const url = new URL(request.url)
    const page = parsePage(url)

    const data = await listPublicArticlePage({
      ...page,
      categoryId: optionalId(url.searchParams.get('categoryId'), 'categoryId'),
      tagId: optionalId(url.searchParams.get('tagId'), 'tagId'),
      keyword: url.searchParams.get('keyword')?.trim() || undefined,
    })

    return ok(data, '操作成功', { headers: PUBLIC_CACHE_HEADERS })
  })
}
