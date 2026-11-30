import { connection } from 'next/server'
import { handle, ok } from '@/server/http/result'
import { listCategories } from '@/server/services/articles'
import { cached, PUBLIC_CACHE_HEADERS } from '@/server/cache'

export async function GET() {
  await connection()

  return handle(async () => {
    const data = await cached('public:categories', 60, listCategories)
    return ok(data, '操作成功', { headers: PUBLIC_CACHE_HEADERS })
  })
}
