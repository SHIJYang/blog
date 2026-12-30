import { and, asc, desc, eq, inArray } from 'drizzle-orm'
import { getDb } from '../db/client'
import {
  idea,
  ideaAnalysis,
  ideaRelation,
  ideaState,
  ideaTransition,
  ideaTransitionRule,
  memoryInsight,
  sysUser,
  type IdeaRow,
} from '../db/schema'
import { AppError } from '../http/result'
import type { AuthUser } from '../http/auth'
import { chat, embed, normalizeVector } from './ai/client'
import { resolveActiveProvider } from './ai/provider'
import { SCENE_ANALYZE, SCENE_CHALLENGE, resolvePrompt } from './ai/prompt'
import { isAgentSkillEnabled } from './ai/settings'
import { resolveSkillPrompt } from './ai/skills'

/**
 * 念生：想法工作台（对应旧后端 IdeaService / IdeaStateMachineService）。
 * 六态状态机表驱动；AI 分析与质疑只追加、永不覆盖原文。
 */
export const IDEA_KIND = { ANALYZE: 'analyze', CHALLENGE: 'challenge' } as const

function resolveScope(user: AuthUser, targetUserId?: number | null) {
  if (user.role !== 'ADMIN') return user.id
  return targetUserId ?? null
}

function joinTags(tags?: string[] | null): string[] {
  if (!tags || tags.length === 0) return []
  const values: string[] = []
  for (const raw of tags) {
    const tag = raw?.trim()
    if (!tag) continue
    values.push(tag.length > 24 ? tag.slice(0, 24) : tag)
    if (values.length >= 8) break
  }
  return [...new Set(values)]
}

async function allowedTargets(fromState: string) {
  if (!fromState) return []
  const db = getDb()
  const rows = await db
    .select({ toState: ideaTransitionRule.toState })
    .from(ideaTransitionRule)
    .where(eq(ideaTransitionRule.fromState, fromState))
  return rows.map((row) => row.toState)
}

async function loadAllRules() {
  const db = getDb()
  const rows = await db.select().from(ideaTransitionRule)
  const map = new Map<string, string[]>()
  for (const row of rows) {
    const list = map.get(row.fromState) ?? []
    list.push(row.toState)
    map.set(row.fromState, list)
  }
  return map
}

async function getOwnedIdea(user: AuthUser, ideaId: number, targetUserId?: number | null) {
  const db = getDb()
  const [row] = await db
    .select()
    .from(idea)
    .where(and(eq(idea.id, ideaId), eq(idea.isDeleted, 0)))
    .limit(1)
  if (!row) throw new AppError(404, '想法不存在')
  if (user.role !== 'ADMIN' && row.userId !== user.id) {
    throw new AppError(403, '无权访问该想法')
  }
  if (user.role === 'ADMIN' && targetUserId != null && row.userId !== targetUserId) {
    throw new AppError(403, '该想法不属于所选用户')
  }
  return row
}

async function stateMap() {
  const states = await listStates()
  return new Map(states.map((state) => [state.code, state]))
}

function toVo(
  row: IdeaRow,
  states: Map<string, typeof ideaState.$inferSelect>,
  targets: string[],
  username: string | null,
) {
  const state = states.get(row.state)
  return {
    id: row.id,
    userId: row.userId,
    username,
    content: row.content,
    state: row.state,
    stateName: state?.name ?? row.state,
    stateColor: state?.color ?? '',
    isTerminal: state?.isTerminal ?? 0,
    priority: row.priority,
    tags: (row.tags ?? []).join(','),
    source: row.source,
    sourceInsightId: row.sourceInsightId,
    createTime: row.createTime,
    updateTime: row.updateTime,
    allowedTargets: targets,
  }
}

async function detailVo(user: AuthUser, row: IdeaRow, targetUserId?: number | null) {
  const states = await stateMap()
  let username: string | null = null
  if (user.role === 'ADMIN' && row.userId !== user.id) {
    const db = getDb()
    const [author] = await db
      .select({ nickname: sysUser.nickname, username: sysUser.username })
      .from(sysUser)
      .where(eq(sysUser.id, row.userId))
      .limit(1)
    username = author ? author.nickname?.trim() || author.username : null
  }
  void targetUserId
  return toVo(row, states, await allowedTargets(row.state), username)
}

async function recordTransition(
  ideaId: number,
  userId: number,
  fromState: string | null,
  toState: string,
  trigger: string,
  reason: string | null,
) {
  const db = getDb()
  await db.insert(ideaTransition).values({
    ideaId,
    userId,
    fromState,
    toState,
    trigger: trigger || 'manual',
    reason,
  })
}

async function embedIdeaSafe(ideaId: number, text: string) {
  try {
    const vector = await embed(text)
    if (vector && vector.length > 0) {
      const db = getDb()
      await db
        .update(idea)
        .set({ embedding: normalizeVector(vector) })
        .where(eq(idea.id, ideaId))
    }
  } catch (error) {
    console.warn('[idea] 向量化失败（不阻断）:', (error as Error).message)
  }
}

const GRAPH_NODE_LIMIT = 120
const GRAPH_EDGE_LIMIT = 300
const GRAPH_TAG_EDGE_PER_NODE = 5

type GraphNode = {
  id: number
  title: string
  state: string
  priority: number
  tags: string[]
}

type GraphEdge = {
  from: number
  to: number
  type: string
  weight: number
}

/**
 * 关系图谱：节点 = 想法；边优先取 idea_relation，
 * 边过少时用共享标签补弱边（权重 = 共享标签数），保证图谱不空。
 */
export async function ideaGraph(user: AuthUser, targetUserId?: number | null) {
  const db = getDb()
  const scope = resolveScope(user, targetUserId)
  const conditions = [eq(idea.isDeleted, 0)]
  if (scope !== null) conditions.push(eq(idea.userId, scope))

  const rows = await db
    .select({
      id: idea.id,
      content: idea.content,
      state: idea.state,
      priority: idea.priority,
      tags: idea.tags,
    })
    .from(idea)
    .where(and(...conditions))
    .orderBy(desc(idea.priority), desc(idea.updateTime))
    .limit(GRAPH_NODE_LIMIT)

  const nodes: GraphNode[] = rows.map((row) => {
    const firstLine = (row.content ?? '').split('\n')[0].trim()
    return {
      id: row.id,
      title: firstLine.length > 60 ? `${firstLine.slice(0, 60)}…` : firstLine,
      state: row.state,
      priority: row.priority,
      tags: row.tags ?? [],
    }
  })

  if (nodes.length === 0) {
    return { nodes: [], edges: [], source: 'relation' as const }
  }

  const nodeIds = new Set(nodes.map((node) => node.id))
  const relationConditions = [inArray(ideaRelation.fromIdeaId, [...nodeIds])]
  if (scope !== null) relationConditions.push(eq(ideaRelation.userId, scope))
  const relations = await db
    .select({
      from: ideaRelation.fromIdeaId,
      to: ideaRelation.toIdeaId,
      type: ideaRelation.relType,
      weight: ideaRelation.weight,
    })
    .from(ideaRelation)
    .where(and(...relationConditions))

  const edges: GraphEdge[] = []
  const seen = new Set<string>()
  for (const relation of relations) {
    if (!nodeIds.has(relation.from) || !nodeIds.has(relation.to)) continue
    const key = edgeKey(relation.from, relation.to)
    if (seen.has(key)) continue
    seen.add(key)
    edges.push({
      from: relation.from,
      to: relation.to,
      type: relation.type ?? 'related',
      weight: Number(relation.weight ?? 1),
    })
    if (edges.length >= GRAPH_EDGE_LIMIT) break
  }
  const relationEdgeCount = edges.length

  if (edges.length < Math.max(1, nodes.length * 0.15)) {
    const tagEdges: Array<GraphEdge & { shared: number }> = []
    for (let i = 0; i < nodes.length; i += 1) {
      let perNode = 0
      for (let j = i + 1; j < nodes.length; j += 1) {
        if (perNode >= GRAPH_TAG_EDGE_PER_NODE) break
        const key = edgeKey(nodes[i].id, nodes[j].id)
        if (seen.has(key)) continue
        const shared = sharedTagCount(nodes[i].tags, nodes[j].tags)
        if (shared === 0) continue
        tagEdges.push({
          from: nodes[i].id,
          to: nodes[j].id,
          type: 'tag',
          weight: shared,
          shared,
        })
        perNode += 1
      }
    }
    tagEdges.sort((a, b) => b.shared - a.shared)
    for (const edge of tagEdges) {
      if (edges.length >= GRAPH_EDGE_LIMIT) break
      const key = edgeKey(edge.from, edge.to)
      if (seen.has(key)) continue
      seen.add(key)
      edges.push({ from: edge.from, to: edge.to, type: edge.type, weight: edge.weight })
    }
  }

  const source = relationEdgeCount === 0 ? 'tag' : edges.length > relationEdgeCount ? 'mixed' : 'relation'
  return { nodes, edges, source }
}

function edgeKey(a: number, b: number) {
  return a < b ? `${a}-${b}` : `${b}-${a}`
}

function sharedTagCount(a: string[], b: string[]) {
  if (a.length === 0 || b.length === 0) return 0
  const set = new Set(a)
  let count = 0
  for (const tag of new Set(b)) {
    if (set.has(tag)) count += 1
  }
  return count
}

export async function listStates() {
  const db = getDb()
  return db.select().from(ideaState).orderBy(asc(ideaState.sort))
}

/** 看板：按六态分组 */
export async function ideaBoard(user: AuthUser, targetUserId?: number | null) {
  const db = getDb()
  const scope = resolveScope(user, targetUserId)
  const conditions = [eq(idea.isDeleted, 0)]
  if (scope !== null) conditions.push(eq(idea.userId, scope))

  const rows = await db
    .select()
    .from(idea)
    .where(and(...conditions))
    .orderBy(desc(idea.priority), desc(idea.createTime))

  const states = await listStates()
  const rules = await loadAllRules()

  const usernames = new Map<number, string>()
  if (user.role === 'ADMIN') {
    const userIds = [...new Set(rows.map((row) => row.userId))]
    if (userIds.length) {
      const authors = await db
        .select({ id: sysUser.id, nickname: sysUser.nickname, username: sysUser.username })
        .from(sysUser)
        .where(inArray(sysUser.id, userIds))
      for (const author of authors) {
        usernames.set(author.id, author.nickname?.trim() || author.username)
      }
    }
  }

  const grouped = new Map<string, ReturnType<typeof toVo>[]>()
  const stateMapValue = new Map(states.map((state) => [state.code, state]))
  for (const row of rows) {
    const list = grouped.get(row.state) ?? []
    list.push(
      toVo(row, stateMapValue, rules.get(row.state) ?? [], usernames.get(row.userId) ?? null),
    )
    grouped.set(row.state, list)
  }

  return states.map((state) => {
    const list = grouped.get(state.code) ?? []
    return {
      code: state.code,
      name: state.name,
      sort: state.sort,
      color: state.color,
      isTerminal: state.isTerminal,
      count: list.length,
      ideas: list,
    }
  })
}

export async function ideaDetail(user: AuthUser, ideaId: number, targetUserId?: number | null) {
  const row = await getOwnedIdea(user, ideaId, targetUserId)
  return detailVo(user, row, targetUserId)
}

export async function createIdea(
  user: AuthUser,
  input: { content?: string; tags?: string[]; priority?: number },
) {
  const content = (input.content ?? '').trim()
  if (!content) throw new AppError(400, '想法内容不能为空')
  if (content.length > 4000) throw new AppError(400, '想法内容不能超过 4000 字')

  const db = getDb()
  const [row] = await db
    .insert(idea)
    .values({
      userId: user.id,
      content,
      state: 'seed',
      priority: Math.max(0, Math.min(9, input.priority ?? 0)),
      tags: joinTags(input.tags),
      source: 1,
    })
    .returning()

  if (!row) throw new AppError(500, '想法保存失败')
  await recordTransition(row.id, user.id, null, 'seed', 'manual', '创建')
  await embedIdeaSafe(row.id, content)
  return detailVo(user, row)
}

/** 拾光闪光点一键升级为想法（复制非引用，仅留痕） */
export async function createIdeaFromInsight(user: AuthUser, insightId: number) {
  const db = getDb()
  const [insight] = await db
    .select()
    .from(memoryInsight)
    .where(and(eq(memoryInsight.id, insightId), eq(memoryInsight.isDeleted, 0)))
    .limit(1)
  if (!insight) throw new AppError(404, '闪光点不存在')
  if (user.role !== 'ADMIN' && insight.userId !== user.id) {
    throw new AppError(403, '无权使用他人的闪光点')
  }

  const [row] = await db
    .insert(idea)
    .values({
      userId: user.id,
      content: insight.content,
      state: 'seed',
      priority: 0,
      tags: insight.emotion ? [insight.emotion] : [],
      source: 2,
      sourceInsightId: insightId,
    })
    .returning()
  if (!row) throw new AppError(500, '想法保存失败')

  await recordTransition(row.id, user.id, null, 'seed', 'manual', '由闪光点升级')
  await embedIdeaSafe(row.id, row.content)
  return detailVo(user, row)
}

export async function updateIdea(
  user: AuthUser,
  ideaId: number,
  input: { content?: string; tags?: string[]; priority?: number },
  targetUserId?: number | null,
) {
  const existing = await getOwnedIdea(user, ideaId, targetUserId)
  const update: Partial<typeof idea.$inferInsert> = { updateTime: new Date() }
  let contentChanged = false

  if (input.content != null) {
    const content = input.content.trim()
    if (!content) throw new AppError(400, '想法内容不能为空')
    contentChanged = content !== existing.content
    update.content = content
  }
  if (input.tags != null) update.tags = joinTags(input.tags)
  if (input.priority != null) update.priority = Math.max(0, Math.min(9, input.priority))

  const db = getDb()
  const [row] = await db.update(idea).set(update).where(eq(idea.id, ideaId)).returning()
  if (contentChanged && row) await embedIdeaSafe(ideaId, row.content)

  return detailVo(user, row ?? existing, targetUserId)
}

export async function deleteIdea(user: AuthUser, ideaId: number, targetUserId?: number | null) {
  await getOwnedIdea(user, ideaId, targetUserId)
  const db = getDb()
  await db.update(idea).set({ isDeleted: 1, updateTime: new Date() }).where(eq(idea.id, ideaId))
}

export async function moveIdea(
  user: AuthUser,
  ideaId: number,
  toState: string,
  reason: string | null | undefined,
  targetUserId?: number | null,
) {
  const existing = await getOwnedIdea(user, ideaId, targetUserId)
  if (!toState?.trim()) throw new AppError(400, '目标状态不能为空')
  if (toState === existing.state) throw new AppError(400, '状态未变化')

  const targets = await allowedTargets(existing.state)
  if (!targets.includes(toState)) {
    throw new AppError(409, `不允许从 ${existing.state} 迁移到 ${toState}`)
  }

  const db = getDb()
  const [row] = await db
    .update(idea)
    .set({ state: toState, updateTime: new Date() })
    .where(eq(idea.id, ideaId))
    .returning()

  await recordTransition(ideaId, existing.userId, existing.state, toState, 'manual', reason ?? null)
  return detailVo(user, row ?? existing, targetUserId)
}

export async function ideaHistory(user: AuthUser, ideaId: number, targetUserId?: number | null) {
  await getOwnedIdea(user, ideaId, targetUserId)
  const db = getDb()
  return db
    .select()
    .from(ideaTransition)
    .where(eq(ideaTransition.ideaId, ideaId))
    .orderBy(desc(ideaTransition.createTime))
}

async function resolveModel() {
  try {
    const provider = await resolveActiveProvider()
    return provider.model
  } catch {
    return 'unavailable'
  }
}

function parseJson(raw: string | null): Record<string, unknown> | null {
  if (!raw?.trim()) return null
  let text = raw.trim()
  if (text.startsWith('```')) {
    text = text.replace(/^```[a-zA-Z]*\s*/, '').replace(/```\s*$/, '').trim()
  }
  const start = text.indexOf('{')
  const end = text.lastIndexOf('}')
  if (start < 0 || end <= start) return null
  try {
    return JSON.parse(text.slice(start, end + 1)) as Record<string, unknown>
  } catch {
    return null
  }
}

function degradedResult(raw: string | null) {
  return {
    degraded: true,
    raw,
    message: !raw?.trim()
      ? 'AI 暂不可用（供应商未配置或调用失败），已降级记录'
      : '模型输出无法解析为结构化 JSON，已降级为纯文本',
  }
}

function buildUserMessage(row: IdeaRow) {
  let text = `想法内容：\n${row.content}`
  if (row.tags?.length) text += `\n\n标签：${row.tags.join(',')}`
  text += `\n\n当前状态：${row.state}`
  return text
}

/** AI 分析 / 质疑：始终追加，不覆盖原文 */
export async function analyzeIdea(
  user: AuthUser,
  ideaId: number,
  kind: string,
  targetUserId?: number | null,
) {
  const row = await getOwnedIdea(user, ideaId, targetUserId)
  const challenge = kind === IDEA_KIND.CHALLENGE
  const scene = challenge ? SCENE_CHALLENGE : SCENE_ANALYZE
  const basePrompt = await resolvePrompt(scene)
  const prompt = await resolveSkillPrompt(scene, basePrompt, { userId: user.id })

  let raw: string | null = null
  let parsed: Record<string, unknown> | null = null
  let degraded = 0

  try {
    if (!(await isAgentSkillEnabled(scene))) {
      throw new Error('该 AI 能力已在后台停用')
    }
    raw = await chat(prompt, [buildUserMessage(row)], 900, 0.6)
    parsed = parseJson(raw)
    if (!parsed) degraded = 1
  } catch (error) {
    degraded = 1
    console.warn('[idea] AI 调用失败，降级记录:', (error as Error).message)
  }

  const result = degraded === 1 ? degradedResult(raw) : (parsed as Record<string, unknown>)

  const db = getDb()
  const [analysis] = await db
    .insert(ideaAnalysis)
    .values({
      ideaId,
      userId: row.userId,
      kind: challenge ? IDEA_KIND.CHALLENGE : IDEA_KIND.ANALYZE,
      model: await resolveModel(),
      promptScene: scene,
      resultJson: result,
      degraded,
    })
    .returning()

  return {
    id: analysis?.id,
    kind: analysis?.kind,
    model: analysis?.model,
    promptScene: analysis?.promptScene,
    degraded,
    result,
    createTime: analysis?.createTime ?? new Date(),
  }
}

export async function ideaAnalyses(
  user: AuthUser,
  ideaId: number,
  kind?: string | null,
  targetUserId?: number | null,
) {
  await getOwnedIdea(user, ideaId, targetUserId)
  const db = getDb()
  const conditions = [eq(ideaAnalysis.ideaId, ideaId)]
  if (kind?.trim()) conditions.push(eq(ideaAnalysis.kind, kind.trim()))

  const rows = await db
    .select()
    .from(ideaAnalysis)
    .where(and(...conditions))
    .orderBy(desc(ideaAnalysis.createTime))

  return rows.map((row) => ({
    id: row.id,
    kind: row.kind,
    model: row.model,
    promptScene: row.promptScene,
    degraded: row.degraded,
    result: row.resultJson,
    createTime: row.createTime,
  }))
}
