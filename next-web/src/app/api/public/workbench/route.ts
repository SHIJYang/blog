import { after, connection } from 'next/server'
import { handle, ok } from '@/server/http/result'
import { cached, PUBLIC_CACHE_HEADERS } from '@/server/cache'
import { loadPublicWorkbench, runAutoRefresh } from '@/server/services/workbench/projects'

export async function GET() {
  await connection()

  return handle(async () => {
    const result = await cached('public:workbench', 30, loadPublicWorkbench)
    if (result.refreshTargets.length) {
      after(async () => {
        try {
          await runAutoRefresh(result.refreshTargets)
        } catch {
          // 后台自动刷新失败不影响公开列表
        }
      })
    }
    return ok(result.data, '操作成功', { headers: PUBLIC_CACHE_HEADERS })
  })
}
