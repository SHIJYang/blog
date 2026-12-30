import { connection } from 'next/server'
import { z } from 'zod'
import { and, eq } from 'drizzle-orm'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { getAuthUser, getUserFromToken, requireUser } from '@/server/http/auth'
import { getDb } from '@/server/db/client'
import { memoryNote, memoryPhoto } from '@/server/db/schema'
import {
  addChatImage,
  chatWithMemory,
  condenseMemory,
  createFragment,
  createPhotoMemory,
  createTextMemory,
  getOpening,
} from '@/server/services/memory/core'
import {
  abandonMemory,
  emotionStats,
  memoriesOnThisDay,
  memoryDetail,
  memoryStat,
  memoryTimeline,
  pageMemories,
  searchMemories,
  setMemoryPrivacy,
  updateMemory,
} from '@/server/services/memory/query'
import { addInsight, deleteInsight, listByMemoryId } from '@/server/services/memory/insight'
import { mergeEmotions } from '@/server/services/memory/emotion'
import {
  getSealedToken,
  isUnlockedByToken,
  pinStatus,
  requireReadable,
  setPin,
  verifyPin,
} from '@/server/services/memory/pin'
import { getPublishedArticleId, publishMemory } from '@/server/services/memory/projection'
import { annualReport } from '@/server/services/memory/annual'
import { phaseState } from '@/server/services/memory/phase'
import { articleIsMine, articleToMemory, memoryToArticle } from '@/server/services/memory/bridge'
import { assertAiRateLimit } from '@/server/services/memory/rate-limit'
import { scheduleAutoCondense } from '@/server/services/memory/auto-condense'
import {
  detectPhotoMime,
  readMemoryPhotoBytes,
} from '@/server/services/memory/photo'

type RouteContext = { params: Promise<{ segments?: string[] }> }

function optionalInt(raw: string | null, name: string) {
  if (raw === null || raw === '') return undefined
  const value = Number(raw)
  if (!Number.isInteger(value)) throw new AppError(400, `${name} 参数不合法`)
  return value
}

function requiredInt(raw: string | null, name: string) {
  const value = optionalInt(raw, name)
  if (value === undefined) throw new AppError(400, `${name} 不能为空`)
  return value
}

async function readForm(request: Request) {
  try {
    return await request.formData()
  } catch {
    throw new AppError(400, '请求体不是合法表单')
  }
}

function requireFile(form: FormData) {
  const file = form.get('file')
  if (!(file instanceof File) || file.size === 0) throw new AppError(400, '请上传照片')
  return file
}

function sseFrame(event: string, data: unknown) {
  return `event: ${event}\ndata: ${JSON.stringify(data)}\n\n`
}

/** 照片由端点自行鉴权：public 允许匿名；private 仅本人/管理员；sealed 还需 PIN 令牌 */
async function servePhoto(request: Request, id: number) {  const db = getDb()
  const [photo] = await db
    .select()
    .from(memoryPhoto)
    .where(and(eq(memoryPhoto.id, id), eq(memoryPhoto.isDeleted, 0)))
    .limit(1)
  if (!photo) return new Response(null, { status: 404 })

  const [note] = photo.memoryId
    ? await db.select().from(memoryNote).where(eq(memoryNote.id, photo.memoryId)).limit(1)
    : []

  const url = new URL(request.url)
  const user =
    (await getAuthUser(request)) ?? (await getUserFromToken(url.searchParams.get('token') ?? ''))

  if (!note) {
    if (!user || user.id !== photo.userId) return new Response(null, { status: 403 })
  } else if (note.privacy !== 0) {
    // 私密照片：本人或管理员（前端管理端）可读；封存仍需本人 PIN 令牌
    const owner = !!user && user.id === note.userId
    const admin = user?.role === 'ADMIN'
    if (!owner && !admin) return new Response(null, { status: 403 })
    if (note.privacy === 2) {
      if (!owner) return new Response(null, { status: 403 })
      const unlocked = await isUnlockedByToken(note.userId, getSealedToken(request))
      if (!unlocked) return new Response(null, { status: 403 })
    }
  }

  try {
    const bytes = await readMemoryPhotoBytes(photo)
    return new Response(new Uint8Array(bytes), {
      headers: {
        'Content-Type': detectPhotoMime(bytes),
        'Cache-Control': 'private, max-age=0, must-revalidate',
      },
    })
  } catch (error) {
    const status = error instanceof AppError ? error.code : 500
    return new Response(null, { status })
  }
}

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  const { segments = [] } = await params
  if (segments[0] === 'photo') {
    const id = Number(segments[1])
    if (!Number.isInteger(id)) return new Response(null, { status: 400 })
    return servePhoto(request, id)
  }

  return handle(async () => {
    const user = await requireUser(request)
    const url = new URL(request.url)
    // 只有管理员在前端管理端显式声明 scope=all 才跨用户；App 永远不传，因此只看自己
    const allowAll = user.role === 'ADMIN' && url.searchParams.get('scope') === 'all'

    switch (segments[0]) {
      case 'list': {
        const data = await pageMemories(user, request, {
          ...parsePage(url),
          status: optionalInt(url.searchParams.get('status'), 'status'),
          order: url.searchParams.get('order') ?? undefined,
          userId: optionalInt(url.searchParams.get('userId'), 'userId'),
          allowAll,
        })
        scheduleAutoCondense()
        return ok(data)
      }
      case 'search': {
        const data = await searchMemories(user, request, {
          ...parsePage(url),
          keyword: url.searchParams.get('keyword') ?? undefined,
          userId: optionalInt(url.searchParams.get('userId'), 'userId'),
          allowAll,
        })
        return ok(data)
      }
      case 'detail':
        return ok(
          await memoryDetail(
            user,
            request,
            requiredInt(url.searchParams.get('memoryId'), 'memoryId'),
            allowAll,
          ),
        )
      case 'stat':
        return ok(
          await memoryStat(
            user,
            optionalInt(url.searchParams.get('userId'), 'userId'),
            allowAll,
          ),
        )
      case 'emotion': {
        if (segments[1] !== 'stats') throw new AppError(404, '接口不存在')
        return ok(
          await emotionStats(
            user,
            optionalInt(url.searchParams.get('userId'), 'userId'),
            allowAll,
          ),
        )
      }
      case 'insights': {
        const memoryId = requiredInt(url.searchParams.get('memoryId'), 'memoryId')
        const db = getDb()
        const [note] = await db
          .select()
          .from(memoryNote)
          .where(and(eq(memoryNote.id, memoryId), eq(memoryNote.isDeleted, 0)))
          .limit(1)
        if (!note) throw new AppError(404, '记忆不存在')
        await requireReadable(note, user.id, request, allowAll)
        return ok(await listByMemoryId(note.userId, memoryId))
      }
      case 'timeline':
        return ok(
          await memoryTimeline(
            user,
            request,
            optionalInt(url.searchParams.get('year'), 'year'),
            optionalInt(url.searchParams.get('month'), 'month'),
          ),
        )
      case 'on-this-day':
        return ok(await memoriesOnThisDay(user, request, url.searchParams.get('date')))
      case 'annual': {
        const year = optionalInt(url.searchParams.get('year'), 'year') ?? new Date().getFullYear()
        if (year < 2000 || year > 2100) throw new AppError(400, 'year 参数不合法')
        return ok(await annualReport(user, year))
      }
      case 'phase':
        return ok(await phaseState(user, optionalInt(url.searchParams.get('days'), 'days')))
      case 'article-mine':
        return ok(
          await articleIsMine(
            user,
            requiredInt(url.searchParams.get('articleId'), 'articleId'),
          ),
        )
      case 'pin': {
        if (segments[1] === 'status') return ok(await pinStatus(user.id, request))
        throw new AppError(404, '接口不存在')
      }
      case 'publish-status':
        return ok(
          await getPublishedArticleId(
            requiredInt(url.searchParams.get('memoryId'), 'memoryId'),
            user.id,
          ),
        )
      case 'ai': {
        if (segments[1] !== 'opening') throw new AppError(404, '接口不存在')
        const memoryId = requiredInt(url.searchParams.get('memoryId'), 'memoryId')
        assertAiRateLimit(user.id)
        return ok({ opening: await getOpening(user, memoryId, request) })
      }
      default:
        throw new AppError(404, '接口不存在')
    }
  })
}

const chatSchema = z.object({
  memoryId: z.number().int().positive('记忆ID不能为空'),
  content: z.string().trim().min(1, '消息内容不能为空'),
  stream: z.boolean().optional(),
})

const chatStartSchema = z.object({
  content: z.string().trim().min(1, '内容不能为空').max(2000, '内容不能超过 2000 字'),
})

const condenseSchema = z.object({
  memoryId: z.number().int().positive('memoryId 不能为空'),
  customTitle: z.string().nullable().optional(),
})

const memoryIdSchema = z.object({
  memoryId: z.number().int().positive('memoryId 不能为空'),
})

const privacySchema = z.object({
  memoryId: z.number().int().positive('memoryId 不能为空'),
  privacy: z.number().int(),
})

const updateSchema = z.object({
  memoryId: z.number().int().positive('memoryId 不能为空'),
  autoTitle: z.string().nullable().optional(),
  finalDiary: z.string().nullable().optional(),
  emotions: z.union([z.array(z.string()), z.string()]).nullable().optional(),
})

const fragmentSchema = z.object({
  content: z.string().min(1, '碎念内容不能为空').max(2000, '碎念内容不能超过 2000 字'),
  title: z.string().optional(),
  emotions: z.array(z.string()).optional(),
  privacy: z.number().int().optional(),
})

const insightAddSchema = z.object({
  memoryId: z.number().int().positive('memoryId 不能为空'),
  content: z.string().min(1, '闪光点内容不能为空'),
})

const pinSchema = z.object({ pin: z.string() })

const articleIdSchema = z.object({
  articleId: z.number().int().positive('articleId 不能为空'),
})

export async function POST(request: Request, { params }: RouteContext) {
  return handle(async () => {
    const user = await requireUser(request)
    const { segments = [] } = await params

    switch (segments[0]) {
      case 'create': {
        const form = await readForm(request)
        return ok(await createPhotoMemory(user, requireFile(form)))
      }
      case 'chat': {
        if (segments[1] === 'start') {
          const body = await parseJsonBody(request, chatStartSchema)
          assertAiRateLimit(user.id)
          return ok(await createTextMemory(user, body))
        }
        if (segments[1] === 'send') {
          const body = await parseJsonBody(request, chatSchema)
          assertAiRateLimit(user.id)
          if (body.stream) {
            const encoder = new TextEncoder()
            let closed = false
            const stream = new ReadableStream<Uint8Array>({
              start(controller) {
                const send = (event: string, data: unknown) => {
                  if (closed) return
                  try {
                    controller.enqueue(encoder.encode(sseFrame(event, data)))
                  } catch {
                    closed = true
                  }
                }
                const finish = () => {
                  if (closed) return
                  closed = true
                  try {
                    controller.close()
                  } catch {
                    // 客户端已断开
                  }
                }
                send('meta', { memoryId: body.memoryId })
                void chatWithMemory(user, body.memoryId, body.content, request, {
                  onDelta: (text) => send('delta', { text }),
                  onTool: (trace) => send('tool', trace),
                })
                  .then((result) => {
                    send('done', result)
                    finish()
                  })
                  .catch((error: unknown) => {
                    if (error instanceof AppError) {
                      if (error.code !== 403 && error.code !== 400) {
                        console.warn('[memory] chat stream failed:', error.message)
                      }
                      send('error', { code: error.code, message: error.message })
                    } else {
                      console.error('[memory] chat stream failed:', error)
                      send('error', { code: 500, message: 'AI 服务暂时不可用，请稍后再试' })
                    }
                    finish()
                  })
              },
              cancel() {
                closed = true
              },
            })
            return new Response(stream, {
              status: 200,
              headers: {
                'Content-Type': 'text/event-stream; charset=utf-8',
                'Cache-Control': 'no-cache, no-transform',
                Connection: 'keep-alive',
                'X-Accel-Buffering': 'no',
              },
            })
          }
          return ok(await chatWithMemory(user, body.memoryId, body.content, request))
        }
        if (segments[1] === 'img') {
          const form = await readForm(request)
          const rawId = form.get('memoryId') ?? new URL(request.url).searchParams.get('memoryId')
          const memoryId = requiredInt(rawId === null ? null : String(rawId), 'memoryId')
          return ok(await addChatImage(user, memoryId, requireFile(form), request))
        }
        throw new AppError(404, '接口不存在')
      }
      case 'condense': {
        const body = await parseJsonBody(request, condenseSchema)
        assertAiRateLimit(user.id)
        return ok(await condenseMemory(user, body.memoryId, body.customTitle, request))
      }
      case 'abandon': {
        const body = await parseJsonBody(request, memoryIdSchema)
        await abandonMemory(user, body.memoryId)
        return ok('已废弃')
      }
      case 'privacy': {
        const body = await parseJsonBody(request, privacySchema)
        return ok(await setMemoryPrivacy(user, request, body.memoryId, body.privacy))
      }
      case 'update': {
        const body = await parseJsonBody(request, updateSchema)
        const emotions =
          body.emotions === null || body.emotions === undefined
            ? null
            : Array.isArray(body.emotions)
              ? body.emotions
              : body.emotions
                  .split(',')
                  .map((item) => item.trim())
                  .filter(Boolean)
        return ok(
          await updateMemory(user, request, body.memoryId, {
            autoTitle: body.autoTitle,
            finalDiary: body.finalDiary,
            emotions,
          }),
        )
      }
      case 'emotion': {
        if (segments[1] !== 'merge') throw new AppError(404, '接口不存在')
        // 情绪归并只作用于自己的记忆；管理员也不能批量改写他人记忆
        await mergeEmotions(user.id)
        return ok('情绪归并完成')
      }
      case 'insight': {
        if (segments[1] === 'add') {
          const body = await parseJsonBody(request, insightAddSchema)
          const db = getDb()
          const [note] = await db
            .select()
            .from(memoryNote)
            .where(and(eq(memoryNote.id, body.memoryId), eq(memoryNote.isDeleted, 0)))
            .limit(1)
          if (!note) throw new AppError(404, '记忆不存在')
          if (note.userId !== user.id) {
            throw new AppError(403, '无权操作该记忆')
          }
          assertAiRateLimit(user.id)
          return ok(await addInsight(note.userId, body.memoryId, body.content))
        }
        if (segments[1] === 'delete') {
          const body = await parseJsonBody(
            request,
            z.object({ insightId: z.number().int().positive('insightId 不能为空') }),
          )
          await deleteInsight(user.id, body.insightId)
          return ok('已删除')
        }
        throw new AppError(404, '接口不存在')
      }
      case 'publish': {
        const body = await parseJsonBody(request, memoryIdSchema)
        return ok(await publishMemory(request, user.id, body.memoryId))
      }
      case 'to-article': {
        const body = await parseJsonBody(request, memoryIdSchema)
        assertAiRateLimit(user.id)
        return ok(await memoryToArticle(user, body.memoryId))
      }
      case 'from-article': {
        const body = await parseJsonBody(request, articleIdSchema)
        assertAiRateLimit(user.id)
        return ok(await articleToMemory(user, body.articleId))
      }
      case 'fragment': {
        const body = await parseJsonBody(request, fragmentSchema)
        return ok(await createFragment(user, body))
      }
      case 'pin': {
        if (segments[1] === 'set') {
          const body = await parseJsonBody(request, pinSchema)
          await setPin(user.id, body.pin)
          return ok('PIN 已更新')
        }
        if (segments[1] === 'verify') {
          const body = await parseJsonBody(request, pinSchema)
          return ok(await verifyPin(user.id, body.pin))
        }
        throw new AppError(404, '接口不存在')
      }
      default:
        throw new AppError(404, '接口不存在')
    }
  })
}
