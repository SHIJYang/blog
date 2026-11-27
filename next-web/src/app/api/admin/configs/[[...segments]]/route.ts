import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import {
  deleteConfig,
  getConfigValueByKey,
  listAllConfigs,
  pageConfigs,
  saveConfig,
  updateConfig,
} from '@/server/services/admin'

const configSchema = z.object({
  configKey: z.string().trim().min(1, '配置 Key 不能为空').max(50, '配置 Key 过长'),
  configValue: z.string().optional(),
  configName: z.string().trim().min(1, '配置名称不能为空').max(100, '配置名称过长'),
  isPublic: z.number().int().min(0).max(1).optional(),
})

type RouteContext = { params: Promise<{ segments?: string[] }> }

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments } = await params
    const segment = segments?.[0]

    if (!segment || segment === 'all') {
      return ok(await listAllConfigs())
    }
    if (segment === 'page') {
      const url = new URL(request.url)
      const data = await pageConfigs(parsePage(url), url.searchParams.get('keyword') ?? undefined)
      return ok(data)
    }
    return ok(await getConfigValueByKey(segment))
  })
}

export async function POST(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const body = await parseJsonBody(request, configSchema)
    await saveConfig(body)
    return ok('系统配置创建成功')
  })
}

export async function PUT(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const body = await parseJsonBody(request, configSchema)
    await updateConfig(body)
    return ok('系统配置更新成功')
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments } = await params
    const id = Number(segments?.[0])
    if (!Number.isInteger(id)) throw new AppError(400, '配置 ID 不合法')
    await deleteConfig(id)
    return ok('系统配置删除成功')
  })
}
