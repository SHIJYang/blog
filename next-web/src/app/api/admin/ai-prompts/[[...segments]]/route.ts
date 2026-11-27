import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import { activatePrompt, createPrompt, listAllPrompts, listByScene } from '@/server/services/ai/prompt'

type RouteContext = { params: Promise<{ segments?: string[] }> }

const promptSchema = z.object({
  scene: z.string().trim().min(1, '请填写场景'),
  content: z.string().trim().min(1, '请填写 Prompt 内容'),
  remark: z.string().nullable().optional(),
  activate: z.boolean().nullable().optional(),
})

export async function GET(request: Request) {
  await connection()
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const scene = new URL(request.url).searchParams.get('scene')
    return ok(scene?.trim() ? await listByScene(scene.trim()) : await listAllPrompts())
  })
}

export async function POST(request: Request, { params }: RouteContext) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params

    if (segments.length === 2 && segments[1] === 'activate') {
      const id = Number(segments[0])
      if (!Number.isInteger(id) || id <= 0) throw new AppError(400, 'Prompt ID 不合法')
      await activatePrompt(id)
      return ok('已激活')
    }

    if (segments.length !== 0) throw new AppError(404, '接口不存在')
    const body = await parseJsonBody(request, promptSchema)
    return ok(await createPrompt(body))
  })
}
