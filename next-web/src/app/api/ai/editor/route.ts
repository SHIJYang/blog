import { connection } from 'next/server'
import { z } from 'zod'
import { requireUser } from '@/server/http/auth'
import { AppError, handle } from '@/server/http/result'
import { resolveActiveProvider } from '@/server/services/ai/provider'
import { resolveSkillPrompt } from '@/server/services/ai/skills'
import { isAgentSkillEnabled } from '@/server/services/ai/settings'
import { assertAiRateLimit } from '@/server/services/memory/rate-limit'

/**
 * 后台博客编辑器 AI 代理（替代前端直连 Agnes / 浏览器持有 API Key）。
 * 鉴权沿用登录态；真实供应商 Key 只保存在服务端。
 */
const editorBodySchema = z.object({
  messages: z
    .array(
      z.object({
        role: z.enum(['system', 'user', 'assistant']),
        content: z.union([z.string(), z.array(z.unknown())]),
      }),
    )
    .min(1)
    .max(40),
  temperature: z.number().min(0).max(2).optional(),
  max_tokens: z.number().int().min(1).max(8192).optional(),
})

const UPSTREAM_TIMEOUT_MS = 90_000

export async function POST(request: Request) {
  await connection()

  return handle(async () => {
    const user = await requireUser(request)
    assertAiRateLimit(user.id)

    const raw = await request.json().catch(() => {
      throw new AppError(400, '请求体不是合法 JSON')
    })
    const parsed = editorBodySchema.safeParse(raw)
    if (!parsed.success) {
      throw new AppError(400, 'AI 写作参数不合法')
    }
    if (!(await isAgentSkillEnabled('blog.editor_assist'))) {
      throw new AppError(403, 'AI 写作助手已在后台停用')
    }
    const editorPrompt = await resolveSkillPrompt('blog.editor_assist', undefined, {
      userId: user.id,
    })
    const messages = [
      { role: 'system' as const, content: editorPrompt },
      ...parsed.data.messages.filter((message) => message.role !== 'system'),
    ]

    const provider = await resolveActiveProvider()
    let response: Response
    try {
      response = await fetch(provider.url || provider.baseUrl, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${provider.apiKey}`,
          'Content-Type': 'application/json',
          Accept: 'text/event-stream, application/json',
        },
        body: JSON.stringify({
          model: provider.model,
          messages,
          stream: true,
          temperature: parsed.data.temperature ?? 0.7,
          max_tokens: parsed.data.max_tokens ?? 4096,
        }),
        signal: AbortSignal.timeout(UPSTREAM_TIMEOUT_MS),
      })
    } catch (error) {
      console.error('[ai-editor] 请求模型供应商失败:', (error as Error).message)
      throw new AppError(500, 'AI 服务暂时不可用，请稍后再试')
    }

    if (!response.ok || !response.body) {
      const detail = await response.text().catch(() => '')
      console.error('[ai-editor] 模型供应商返回异常:', response.status, detail.slice(0, 300))
      throw new AppError(500, 'AI 服务暂时不可用，请稍后再试')
    }

    return new Response(response.body, {
      status: 200,
      headers: {
        'Content-Type': response.headers.get('content-type') ?? 'text/event-stream; charset=utf-8',
        'Cache-Control': 'no-cache, no-transform',
        'X-Accel-Buffering': 'no',
      },
    })
  })
}
