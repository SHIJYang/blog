import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import {
  activateProvider,
  createProvider,
  deleteProvider,
  listProviders,
  maskApiKey,
  testProvider,
  updateProvider,
} from '@/server/services/ai/provider'

type RouteContext = { params: Promise<{ segments?: string[] }> }

const providerSchema = z.object({
  name: z.string().trim().min(1, '请填写供应商名称'),
  baseUrl: z.string().trim().min(1, '请填写接口地址'),
  apiKey: z.string().optional(),
  model: z.string().trim().min(1, '请填写模型'),
  enabled: z.number().int().optional(),
})

function mask(row: { apiKey: string }) {
  return { ...row, apiKey: maskApiKey(row.apiKey) }
}

function idOf(segments: string[]) {
  const id = Number(segments[0])
  if (!Number.isInteger(id) || id <= 0) throw new AppError(400, '供应商 ID 不合法')
  return id
}

export async function GET(request: Request) {
  await connection()
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const rows = await listProviders()
    return ok(rows.map(mask))
  })
}

export async function POST(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params

    if (segments.length === 2) {
      const id = idOf(segments)
      if (segments[1] === 'activate') {
        await activateProvider(id)
        return ok('已激活')
      }
      if (segments[1] === 'test') {
        return ok(await testProvider(id))
      }
      throw new AppError(404, '接口不存在')
    }

    if (segments.length !== 0) throw new AppError(404, '接口不存在')
    const body = await parseJsonBody(request, providerSchema)
    const row = await createProvider(body)
    return ok(row ? mask(row) : null)
  })
}

export async function PUT(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params
    if (segments.length !== 1) throw new AppError(404, '接口不存在')

    const body = await parseJsonBody(request, providerSchema)
    const row = await updateProvider(idOf(segments), body)
    return ok(row ? mask(row) : null)
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params
    if (segments.length !== 1) throw new AppError(404, '接口不存在')

    await deleteProvider(idOf(segments))
    return ok('已删除')
  })
}
