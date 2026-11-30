import { connection } from 'next/server'
import { handle, ok, AppError } from '@/server/http/result'
import { publicMemoryDetail, publicMemoryPage } from '@/server/services/memory/query'

type RouteContext = { params: Promise<{ segments?: string[] }> }

function optionalInt(raw: string | null, name: string) {
  if (raw === null || raw === '') return undefined
  const value = Number(raw)
  if (!Number.isInteger(value)) throw new AppError(400, `${name} 参数不合法`)
  return value
}

/** 公开记忆：未登录可读，只暴露昵称/头像 */
export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    const { segments = [] } = await params
    const url = new URL(request.url)

    if (segments.length === 1 && segments[0] === 'page') {
      const current = optionalInt(url.searchParams.get('current'), 'current') ?? 1
      const size = optionalInt(url.searchParams.get('size'), 'size') ?? 10
      return ok(
        await publicMemoryPage(
          current,
          size,
          optionalInt(url.searchParams.get('year'), 'year'),
          optionalInt(url.searchParams.get('month'), 'month'),
          url.searchParams.get('emotion'),
        ),
      )
    }

    if (segments.length === 1) {
      const id = Number(segments[0])
      if (!Number.isInteger(id) || id <= 0) throw new AppError(400, '记忆 ID 不合法')
      return ok(await publicMemoryDetail(id))
    }

    throw new AppError(404, '接口不存在')
  })
}
