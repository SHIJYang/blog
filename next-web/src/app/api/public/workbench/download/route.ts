import { connection } from 'next/server'
import { AppError, handle } from '@/server/http/result'
import { handleWorkbenchDownload } from '@/server/services/workbench/download'

export async function GET(request: Request) {
  await connection()

  return handle(async () => {
    const url = new URL(request.url)
    const projectId = Number(url.searchParams.get('projectId'))
    const asset = (url.searchParams.get('asset') ?? '').trim()
    if (!Number.isInteger(projectId) || projectId <= 0) {
      throw new AppError(400, '项目 ID 不合法')
    }
    if (!asset) throw new AppError(400, '缺少下载项参数')
    return handleWorkbenchDownload(projectId, asset)
  })
}
