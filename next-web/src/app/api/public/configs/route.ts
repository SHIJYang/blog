import { connection } from 'next/server'
import { handle, ok } from '@/server/http/result'
import { getPublicConfigMap } from '@/server/services/site'
import { cached, PUBLIC_CACHE_HEADERS } from '@/server/cache'

export async function GET() {
  await connection()

  return handle(async () => {
    const data = await cached('public:configs', 60, getPublicConfigMap)
    return ok(data, '操作成功', { headers: PUBLIC_CACHE_HEADERS })
  })
}
