import { and, desc, eq, gte, ilike, lte, ne, or, type SQL } from 'drizzle-orm'
import { z } from 'zod'
import { getDb } from '../../db/client'
import { idea, memoryNote } from '../../db/schema'

/**
 * Agent 只读工具集。
 *
 * 约束：
 * - 只读，不写库；写操作仍由业务接口显式完成
 * - 永远按当前登录 userId 隔离（App 内管理员也只看本人）
 * - 统一排除封存记忆 privacy=2，绝不让封存进入 AI 上下文
 * - 返回截断，避免撑爆上下文
 */
export interface AgentToolContext {
  userId: number
}

export interface AgentToolDefinition {
  name: string
  description: string
  parameters: Record<string, unknown>
}

export interface AgentTool {
  definition: AgentToolDefinition
  execute(rawArgs: unknown, ctx: AgentToolContext): Promise<unknown>
}

const MAX_TEXT = 180

function truncateText(value: string | null | undefined, max = MAX_TEXT): string {
  const text = (value ?? '').replace(/\s+/g, ' ').trim()
  if (!text) return ''
  return text.length <= max ? text : `${text.slice(0, max)}…`
}

function escapeLike(value: string): string {
  return value.replace(/[\\%_]/g, '\\$&')
}

function formatDate(value: Date | null | undefined): string | null {
  if (!value) return null
  return new Intl.DateTimeFormat('zh-CN', {
    timeZone: 'Asia/Shanghai',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(value)
}

function parseDateStart(raw: string): Date | null {
  const value = raw.trim()
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return null
  const date = new Date(`${value}T00:00:00+08:00`)
  return Number.isNaN(date.getTime()) ? null : date
}

function parseDateEnd(raw: string): Date | null {
  const value = raw.trim()
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return null
  const date = new Date(`${value}T23:59:59.999+08:00`)
  return Number.isNaN(date.getTime()) ? null : date
}

const searchMemoriesSchema = z.object({
  query: z.string().trim().max(80).optional(),
  limit: z.coerce.number().int().min(1).max(5).optional(),
})

const listRecentMemoriesSchema = z.object({
  from: z.string().trim().max(10).optional(),
  to: z.string().trim().max(10).optional(),
  limit: z.coerce.number().int().min(1).max(8).optional(),
})

const searchIdeasSchema = z.object({
  query: z.string().trim().max(80).optional(),
  state: z.string().trim().max(32).optional(),
  limit: z.coerce.number().int().min(1).max(5).optional(),
})

async function selectMemories(
  userId: number,
  where: SQL | undefined,
  limit: number,
  orderColumn: typeof memoryNote.updateTime | typeof memoryNote.createTime,
) {
  const db = getDb()
  return db
    .select({
      id: memoryNote.id,
      autoTitle: memoryNote.autoTitle,
      finalDiary: memoryNote.finalDiary,
      emotions: memoryNote.emotions,
      finishTime: memoryNote.finishTime,
      createTime: memoryNote.createTime,
    })
    .from(memoryNote)
    .where(
      and(
        eq(memoryNote.userId, userId),
        eq(memoryNote.isDeleted, 0),
        ne(memoryNote.privacy, 2),
        where,
      ),
    )
    .orderBy(desc(orderColumn))
    .limit(limit)
}

const searchMemoriesTool: AgentTool = {
  definition: {
    name: 'search_memories',
    description: '按关键词检索当前用户未封存的记忆（标题/日记），用于回答“我之前记过什么/找找关于某事的记录”',
    parameters: {
      type: 'object',
      properties: {
        query: { type: 'string', description: '检索关键词，为空则按时间倒序返回最近记忆' },
        limit: { type: 'integer', minimum: 1, maximum: 5, description: '返回条数，默认 3' },
      },
      additionalProperties: false,
    },
  },
  async execute(rawArgs, ctx) {
    const args = searchMemoriesSchema.parse(rawArgs ?? {})
    const query = args.query?.trim()
    const limit = args.limit ?? 3
    const keyword = query
      ? or(
          ilike(memoryNote.autoTitle, `%${escapeLike(query)}%`),
          ilike(memoryNote.finalDiary, `%${escapeLike(query)}%`),
        )
      : undefined
    const rows = await selectMemories(ctx.userId, keyword, limit, memoryNote.updateTime)
    return rows.map((row) => ({
      memoryId: row.id,
      title: row.autoTitle?.trim() || '未命名记忆',
      snippet: truncateText(row.finalDiary) || truncateText(row.autoTitle),
      emotions: row.emotions ?? [],
      date: formatDate(row.finishTime ?? row.createTime),
    }))
  },
}

const listRecentMemoriesTool: AgentTool = {
  definition: {
    name: 'list_recent_memories',
    description: '按日期范围列出当前用户未封存的最近记忆，用于回顾某段时间的生活记录',
    parameters: {
      type: 'object',
      properties: {
        from: { type: 'string', description: '起始日期 YYYY-MM-DD（按 Asia/Shanghai）' },
        to: { type: 'string', description: '结束日期 YYYY-MM-DD（按 Asia/Shanghai）' },
        limit: { type: 'integer', minimum: 1, maximum: 8, description: '返回条数，默认 5' },
      },
      additionalProperties: false,
    },
  },
  async execute(rawArgs, ctx) {
    const args = listRecentMemoriesSchema.parse(rawArgs ?? {})
    const limit = args.limit ?? 5
    const conditions: SQL[] = []
    if (args.from) {
      const start = parseDateStart(args.from)
      if (start) conditions.push(gte(memoryNote.createTime, start))
    }
    if (args.to) {
      const end = parseDateEnd(args.to)
      if (end) conditions.push(lte(memoryNote.createTime, end))
    }
    const dateWhere = conditions.length === 0 ? undefined : conditions.length === 1 ? conditions[0] : and(...conditions)
    const rows = await selectMemories(ctx.userId, dateWhere, limit, memoryNote.createTime)
    return rows.map((row) => ({
      memoryId: row.id,
      title: row.autoTitle?.trim() || '未命名记忆',
      snippet: truncateText(row.finalDiary) || truncateText(row.autoTitle),
      emotions: row.emotions ?? [],
      date: formatDate(row.finishTime ?? row.createTime),
    }))
  },
}

const searchIdeasTool: AgentTool = {
  definition: {
    name: 'search_ideas',
    description: '按关键词或状态检索当前用户的想法（念生），用于联系想法与情绪',
    parameters: {
      type: 'object',
      properties: {
        query: { type: 'string', description: '检索关键词，匹配想法正文' },
        state: { type: 'string', description: '可选状态码（如 seed/ferment/verify/action/crystal/dormant）' },
        limit: { type: 'integer', minimum: 1, maximum: 5, description: '返回条数，默认 3' },
      },
      additionalProperties: false,
    },
  },
  async execute(rawArgs, ctx) {
    const args = searchIdeasSchema.parse(rawArgs ?? {})
    const query = args.query?.trim()
    const conditions: SQL[] = [eq(idea.userId, ctx.userId), eq(idea.isDeleted, 0)]
    if (query) conditions.push(ilike(idea.content, `%${escapeLike(query)}%`))
    if (args.state) conditions.push(eq(idea.state, args.state))
    const db = getDb()
    const rows = await db
      .select({
        id: idea.id,
        content: idea.content,
        state: idea.state,
        tags: idea.tags,
        updateTime: idea.updateTime,
      })
      .from(idea)
      .where(and(...conditions))
      .orderBy(desc(idea.updateTime))
      .limit(args.limit ?? 3)
    return rows.map((row) => ({
      ideaId: row.id,
      content: truncateText(row.content),
      state: row.state,
      tags: row.tags ?? [],
      date: formatDate(row.updateTime),
    }))
  },
}

const ALL_TOOLS: Record<string, AgentTool> = {
  search_memories: searchMemoriesTool,
  list_recent_memories: listRecentMemoriesTool,
  search_ideas: searchIdeasTool,
}

export function getAgentTools(names: readonly string[]): AgentTool[] {
  const seen = new Set<string>()
  const result: AgentTool[] = []
  for (const name of names) {
    if (seen.has(name)) continue
    const tool = ALL_TOOLS[name]
    if (!tool) continue
    seen.add(name)
    result.push(tool)
  }
  return result
}

export function listAgentToolDefinitions(): AgentToolDefinition[] {
  return Object.values(ALL_TOOLS).map((tool) => tool.definition)
}

export function isKnownAgentTool(name: string): boolean {
  return Object.prototype.hasOwnProperty.call(ALL_TOOLS, name)
}
