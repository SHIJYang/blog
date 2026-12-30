import { connection } from 'next/server'
import { z } from 'zod'
import { requireUser } from '@/server/http/auth'
import { handle, ok, AppError } from '@/server/http/result'
import {
  getPersonaSettings,
  getUserPersona,
  setUserPersona,
} from '@/server/services/ai/personas'

/**
 * 当前用户可选的 AI 性格人设列表与选择。
 * 只返回启用中的人设；隐藏 prompt 正文，仅暴露展示信息。
 */
const selectSchema = z.object({
  code: z.string().trim().min(1, '请选择人设').max(32),
})

async function personaView(userId: number) {
  const [settings, current] = await Promise.all([
    getPersonaSettings(),
    getUserPersona(userId),
  ])
  return {
    activeCode: current.activeCode,
    defaultCode: settings.defaultCode,
    personas: settings.personas
      .filter((persona) => persona.enabled)
      .map(({ code, name, tagline, description }) => ({
        code,
        name,
        tagline,
        description,
      })),
  }
}

export async function GET(request: Request) {
  await connection()
  return handle(async () => {
    const user = await requireUser(request)
    return ok(await personaView(user.id))
  })
}

export async function PUT(request: Request) {
  await connection()
  return handle(async () => {
    const user = await requireUser(request)
    const raw = await request.json().catch(() => {
      throw new AppError(400, '请求体不是合法 JSON')
    })
    const parsed = selectSchema.safeParse(raw)
    if (!parsed.success) throw new AppError(400, 'AI 性格参数不合法')
    await setUserPersona(user.id, parsed.data.code)
    return ok(await personaView(user.id))
  })
}
