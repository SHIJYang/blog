import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'
import { requireUser } from '@/server/http/auth'
import {
  analyzeIdea,
  createIdea,
  createIdeaFromInsight,
  deleteIdea,
  ideaAnalyses,
  ideaBoard,
  ideaDetail,
  ideaGraph,
  ideaHistory,
  listStates,
  moveIdea,
  updateIdea,
} from '@/server/services/idea'

type RouteContext = { params: Promise<{ segments?: string[] }> }

function optionalInt(raw: string | null, name: string) {
  if (raw === null || raw === '') return undefined
  const value = Number(raw)
  if (!Number.isInteger(value)) throw new AppError(400, `${name} 参数不合法`)
  return value
}

function ideaIdOf(segments: string[]) {
  const id = Number(segments[0])
  if (!Number.isInteger(id) || id <= 0) throw new AppError(400, '想法 ID 不合法')
  return id
}

const saveSchema = z.object({
  content: z.string().min(1, '想法内容不能为空').max(4000, '想法内容不能超过 4000 字'),
  tags: z.array(z.string()).optional(),
  priority: z.number().int().optional(),
})

const moveSchema = z.object({
  toState: z.string().min(1, '目标状态不能为空'),
  reason: z.string().max(255, '迁移理由过长').optional(),
})

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    const user = await requireUser(request)
    const { segments = [] } = await params
    const url = new URL(request.url)
    const targetUserId = scopedTarget(user.role === 'ADMIN', user.id, url)

    if (segments.length === 1) {
      if (segments[0] === 'states') return ok(await listStates())
      if (segments[0] === 'board') return ok(await ideaBoard(user, targetUserId))
      if (segments[0] === 'graph') return ok(await ideaGraph(user, targetUserId))
      return ok(await ideaDetail(user, ideaIdOf(segments), targetUserId))
    }

    if (segments.length === 2) {
      const id = ideaIdOf(segments)
      if (segments[1] === 'history') return ok(await ideaHistory(user, id, targetUserId))
      if (segments[1] === 'analyses') {
        return ok(await ideaAnalyses(user, id, url.searchParams.get('kind'), targetUserId))
      }
    }

    throw new AppError(404, '接口不存在')
  })
}

/**
 * 念生查询/操作范围：App 不传 scope=all，管理员在 App 里也只作用于自己；
 * 只有前端管理端显式传 scope=all 时才允许跨用户。
 */
function scopedTarget(isAdmin: boolean, userId: number, url: URL) {
  const raw = optionalInt(url.searchParams.get('targetUserId'), 'targetUserId')
  const allowAll = isAdmin && url.searchParams.get('scope') === 'all'
  return isAdmin && !allowAll ? userId : raw
}

export async function POST(request: Request, { params }: RouteContext) {
  return handle(async () => {
    const user = await requireUser(request)
    const { segments = [] } = await params
    const url = new URL(request.url)
    const targetUserId = scopedTarget(user.role === 'ADMIN', user.id, url)

    if (segments.length === 0) {
      const body = await parseJsonBody(request, saveSchema)
      return ok(await createIdea(user, body))
    }

    if (segments.length === 1 && segments[0] === 'from-insight') {
      const body = await parseJsonBody(
        request,
        z.object({ insightId: z.number().int().positive('insightId 不能为空') }),
      )
      return ok(await createIdeaFromInsight(user, body.insightId))
    }

    if (segments.length === 2) {
      const id = ideaIdOf(segments)
      if (segments[1] === 'analyze') return ok(await analyzeIdea(user, id, 'analyze', targetUserId))
      if (segments[1] === 'challenge') {
        return ok(await analyzeIdea(user, id, 'challenge', targetUserId))
      }
    }

    throw new AppError(404, '接口不存在')
  })
}

export async function PUT(request: Request, { params }: RouteContext) {
  return handle(async () => {
    const user = await requireUser(request)
    const { segments = [] } = await params
    if (segments.length !== 1) throw new AppError(404, '接口不存在')

    const url = new URL(request.url)
    const targetUserId = scopedTarget(user.role === 'ADMIN', user.id, url)
    const body = await parseJsonBody(request, saveSchema)
    return ok(await updateIdea(user, ideaIdOf(segments), body, targetUserId))
  })
}

export async function PATCH(request: Request, { params }: RouteContext) {
  return handle(async () => {
    const user = await requireUser(request)
    const { segments = [] } = await params
    if (segments.length !== 2 || segments[1] !== 'move') throw new AppError(404, '接口不存在')

    const url = new URL(request.url)
    const targetUserId = scopedTarget(user.role === 'ADMIN', user.id, url)
    const body = await parseJsonBody(request, moveSchema)
    return ok(await moveIdea(user, ideaIdOf(segments), body.toState, body.reason, targetUserId))
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    const user = await requireUser(request)
    const { segments = [] } = await params
    if (segments.length !== 1) throw new AppError(404, '接口不存在')

    const url = new URL(request.url)
    const targetUserId = scopedTarget(user.role === 'ADMIN', user.id, url)
    await deleteIdea(user, ideaIdOf(segments), targetUserId)
    return ok('已删除')
  })
}
