import { connection } from 'next/server'
import { z } from 'zod'
import { and, eq } from 'drizzle-orm'
import { getDb } from '@/server/db/client'
import { aiProvider, blogConfig } from '@/server/db/schema'
import { requireRoles } from '@/server/http/auth'
import { AppError, handle, ok } from '@/server/http/result'
import { assertAiRateLimit } from '@/server/services/memory/rate-limit'

/**
 * Agnes 图片/视频工具后端代理：
 * - 浏览器不再保存或携带 Agnes API Key，Key 统一取 AI 中心的 Agnes 供应商配置
 * - 只转发固定路径与白名单字段，不接受任意 URL
 * - 图片固定 2.5 Flash，视频固定 2.5 Flash；轮询不计入 AI 创建限流
 */
const IMAGE_MODEL = 'agnes-image-2.5-flash'
const VIDEO_MODEL = 'agnes-video-2.5-flash'
const DEFAULT_AGNES_BASE = 'https://api.agnes-ai.cn'

const imageSchema = z.object({
  prompt: z.string().trim().min(1, 'prompt 不能为空').max(4000),
  size: z.string().trim().max(16).optional(),
  ratio: z.string().trim().max(16).optional(),
  image: z.union([z.string().max(20_000_000), z.array(z.string().max(20_000_000)).max(6)]).optional(),
  negative_prompt: z.string().max(2000).optional(),
  return_base64: z.boolean().optional(),
  extra_body: z.record(z.string(), z.unknown()).optional(),
})

const videoSchema = z.object({
  prompt: z.string().trim().min(1, 'prompt 不能为空').max(4000),
  seconds: z
    .string()
    .trim()
    .regex(/^(?:[4-9]|1[0-2])$/, 'seconds 需为 4-12 的字符串')
    .optional(),
  mode: z.enum(['text', 'keyframe', 'reference']),
  size: z.literal('720P').optional(),
  aspect_ratio: z.string().trim().max(16).optional(),
  seed: z.number().int().optional(),
  n: z.number().int().min(1).max(1).optional(),
  first_frame: z.string().trim().max(2000).optional(),
  last_frame: z.string().trim().max(2000).optional(),
  images: z.array(z.string().trim().max(2000)).max(5).optional(),
  audios: z.array(z.string().trim().max(2000)).max(3).optional(),
})

interface AgnesCredential {
  key: string
  base: string
}

async function resolveAgnesCredential(): Promise<AgnesCredential> {
  const db = getDb()
  const rows = await db.select().from(aiProvider)
  const hit = rows.find(
    (row) =>
      row.name.toLowerCase().includes('agnes') ||
      row.baseUrl.includes('agnes-ai') ||
      row.model.toLowerCase().startsWith('agnes-'),
  )
  let key = hit?.apiKey?.trim() ?? ''
  if (!key) {
    const [legacy] = await db
      .select({ value: blogConfig.configValue })
      .from(blogConfig)
      .where(and(eq(blogConfig.configKey, 'agnes_api_key'), eq(blogConfig.isDeleted, 0)))
      .limit(1)
    key = legacy?.value?.trim() ?? ''
  }
  if (!key) key = process.env.AGNES_API_KEY?.trim() ?? ''
  if (!key) {
    throw new AppError(400, '请先在 AI 中心 → 模型供应商中配置 Agnes API Key')
  }
  let base = DEFAULT_AGNES_BASE
  if (hit?.baseUrl) {
    try {
      base = new URL(hit.baseUrl).origin
    } catch {
      // 保留默认值
    }
  }
  return { key, base }
}

function upstreamMessage(body: unknown, fallback: string): string {
  if (body && typeof body === 'object') {
    const record = body as Record<string, unknown>
    if (typeof record.message === 'string' && record.message.trim()) return record.message
    const nested = record.error
    if (nested && typeof nested === 'object') {
      const msg = (nested as Record<string, unknown>).message
      if (typeof msg === 'string' && msg.trim()) return msg
    }
  }
  return fallback
}

async function callAgnes(
  credential: AgnesCredential,
  path: string,
  options: { method: 'GET' | 'POST'; body?: unknown; timeoutMs?: number },
): Promise<unknown> {
  let response: Response
  try {
    response = await fetch(`${credential.base}${path}`, {
      method: options.method,
      headers: {
        Authorization: `Bearer ${credential.key}`,
        'Content-Type': 'application/json',
        Accept: 'application/json',
      },
      ...(options.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
      signal: AbortSignal.timeout(options.timeoutMs ?? 60_000),
    })
  } catch (error) {
    throw new AppError(500, `Agnes 服务暂时不可用：${(error as Error).message}`)
  }
  const text = await response.text()
  let body: unknown = null
  try {
    body = text ? JSON.parse(text) : null
  } catch {
    body = text
  }
  if (!response.ok) {
    throw new AppError(
      500,
      upstreamMessage(body, `Agnes 服务返回异常（HTTP ${response.status}）`),
    )
  }
  return body
}

/** 只允许代取 Agnes 域名下的生成媒体，避免任意 URL 造成 SSRF */
function resolveAgnesMediaUrl(raw: string, credential: AgnesCredential): URL {
  let target: URL
  try {
    target = new URL(raw)
  } catch {
    throw new AppError(400, '媒体地址不合法')
  }
  if (target.protocol !== 'https:' && target.protocol !== 'http:') {
    throw new AppError(400, '媒体地址协议不支持')
  }
  const host = target.hostname.toLowerCase()
  const baseHost = new URL(credential.base).hostname.toLowerCase()
  const allowed =
    host === 'agnes-ai.cn' ||
    host.endsWith('.agnes-ai.cn') ||
    host === baseHost ||
    host.endsWith(`.${baseHost}`)
  if (!allowed) {
    throw new AppError(400, '仅允许获取 Agnes 生成的媒体文件')
  }
  return target
}

type RouteContext = { params: Promise<{ segments?: string[] }> }

export async function POST(request: Request, { params }: RouteContext) {
  await connection()
  return handle(async () => {
    const user = await requireRoles(request, ['ADMIN'])
    assertAiRateLimit(user.id)
    const { segments = [] } = await params
    const raw = await request.json().catch(() => {
      throw new AppError(400, '请求体不是合法 JSON')
    })
    const credential = await resolveAgnesCredential()

    if (segments.length === 1 && segments[0] === 'images') {
      const parsed = imageSchema.safeParse(raw)
      if (!parsed.success) throw new AppError(400, parsed.error.issues[0]?.message ?? '图片参数不合法')
      const data = await callAgnes(credential, '/v1/images/generations', {
        method: 'POST',
        body: { ...parsed.data, model: IMAGE_MODEL },
        timeoutMs: 90_000,
      })
      return ok(data)
    }

    if (segments.length === 1 && segments[0] === 'videos') {
      const parsed = videoSchema.safeParse(raw)
      if (!parsed.success) throw new AppError(400, parsed.error.issues[0]?.message ?? '视频参数不合法')
      const payload = { ...parsed.data }
      if (payload.mode === 'keyframe') {
        if (!payload.first_frame && !payload.last_frame) {
          throw new AppError(400, '关键帧模式至少提供首帧或尾帧')
        }
        // 上游校验：keyframe 模式不能携带 aspect_ratio，宽高比跟随输入图片
        delete payload.aspect_ratio
      }
      if (
        payload.mode === 'reference' &&
        (payload.images?.length ?? 0) === 0 &&
        (payload.audios?.length ?? 0) === 0
      ) {
        throw new AppError(400, '参考模式至少提供一张图片或一段音频')
      }
      const data = await callAgnes(credential, '/v1/videos', {
        method: 'POST',
        body: { ...payload, size: '720P', model: VIDEO_MODEL },
        timeoutMs: 60_000,
      })
      return ok(data)
    }

    throw new AppError(404, '接口不存在')
  })
}

export async function GET(request: Request, { params }: RouteContext) {
  await connection()
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments = [] } = await params
    const credential = await resolveAgnesCredential()

    if (segments.length === 2 && segments[0] === 'images') {
      const id = segments[1]
      if (!id || !/^[A-Za-z0-9._-]{1,128}$/.test(id)) {
        throw new AppError(400, '图片任务 ID 不合法')
      }
      const data = await callAgnes(
        credential,
        `/v1/images/generations/${encodeURIComponent(id)}`,
        { method: 'GET', timeoutMs: 30_000 },
      )
      return ok(data)
    }

    if (segments.length === 2 && segments[0] === 'videos') {
      const videoId = segments[1]
      if (!videoId || !/^[A-Za-z0-9._-]{1,128}$/.test(videoId)) {
        throw new AppError(400, '视频任务 ID 不合法')
      }
      const model = new URL(request.url).searchParams.get('model_name') || VIDEO_MODEL
      if (model !== VIDEO_MODEL && model !== 'agnes-video-2.5') {
        throw new AppError(400, '不支持的视频模型')
      }
      const data = await callAgnes(
        credential,
        `/agnesapi?video_id=${encodeURIComponent(videoId)}&model_name=${encodeURIComponent(model)}`,
        { method: 'GET', timeoutMs: 30_000 },
      )
      return ok(data)
    }

    if (segments.length === 1 && segments[0] === 'media') {
      const rawUrl = new URL(request.url).searchParams.get('url') ?? ''
      if (!rawUrl) throw new AppError(400, '缺少媒体地址')
      const target = resolveAgnesMediaUrl(rawUrl, credential)
      let upstream: Response
      try {
        upstream = await fetch(target, {
          method: 'GET',
          headers: { Authorization: `Bearer ${credential.key}` },
          redirect: 'follow',
          signal: AbortSignal.timeout(120_000),
        })
      } catch (error) {
        throw new AppError(500, `媒体获取失败：${(error as Error).message}`)
      }
      if (!upstream.ok || !upstream.body) {
        throw new AppError(500, `媒体获取失败（HTTP ${upstream.status}）`)
      }
      const headers = new Headers()
      const contentType = upstream.headers.get('content-type')
      if (contentType) headers.set('Content-Type', contentType)
      headers.set('Cache-Control', 'private, max-age=300')
      return new Response(upstream.body, { status: 200, headers })
    }

    throw new AppError(404, '接口不存在')
  })
}
