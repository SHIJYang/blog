import {
  and,
  asc,
  desc,
  eq,
  ilike,
  inArray,
  isNotNull,
  ne,
  or,
  sql,
  type SQL,
} from 'drizzle-orm'
import { getDb } from '../../db/client'
import {
  memoryEmbedding,
  memoryInsight,
  memoryMessage,
  memoryNote,
  memoryUserStat,
  sysUser,
  type MemoryMessageRow,
  type MemoryNoteRow,
} from '../../db/schema'
import { AppError } from '../../http/result'
import { pageResult, type PageQuery } from '../../http/pagination'
import type { AuthUser } from '../../http/auth'
import {
  NOTE_STATUS,
  PRIVACY_SEALED,
  diaryPreview,
  joinEmotions,
  resolveScope,
  splitEmotions,
} from './common'
import { audit, isUnlocked, requireReadable, requireSealedAccess } from './pin'
import { unpublish, syncFromNote } from './projection'
import { countChatting } from './stat'
import { removeByMemoryId, storeEmbedding } from './vector'

/**
 * 记忆查询与统计（对应旧后端 MemoryQueryService）。
 * 权限：普通用户只能查自己；管理员可查所有用户（可传 userId 定位单个用户）。
 */

function noteConditionsForScope(
  scope: number | null,
  unlocked: boolean,
): SQL[] {
  const conditions: SQL[] = [eq(memoryNote.isDeleted, 0)]
  if (scope !== null) conditions.push(eq(memoryNote.userId, scope))
  if (!unlocked) conditions.push(ne(memoryNote.privacy, PRIVACY_SEALED))
  return conditions
}

async function visibilityConditions(
  user: AuthUser,
  targetUserId: number | null | undefined,
  request: Request,
  allowAll = false,
): Promise<SQL[]> {
  const scope = resolveScope(user.role === 'ADMIN', user.id, targetUserId, allowAll)
  const unlocked = scope !== null && scope === user.id && (await isUnlocked(scope, request))
  return noteConditionsForScope(scope, unlocked)
}

export function noteVo(note: MemoryNoteRow) {
  return {
    id: note.id,
    userId: note.userId,
    kind: note.kind,
    coverPhoto: note.coverPhoto,
    coverThumb: note.coverThumb,
    autoTitle: note.autoTitle,
    finalDiary: note.finalDiary,
    status: note.status,
    privacy: note.privacy,
    sealedAt: note.sealedAt,
    emotions: joinEmotions(note.emotions),
    finishTime: note.finishTime,
    publishedArticleId: note.publishedArticleId,
    isDeleted: note.isDeleted,
    createTime: note.createTime,
    updateTime: note.updateTime,
  }
}

export function messageVo(message: MemoryMessageRow) {
  return {
    id: message.id,
    memoryId: message.memoryId,
    userId: message.userId,
    msgType: message.msgType,
    content: message.content,
    imgUrl: message.imgUrl,
    emotion: message.emotion,
    isDeleted: message.isDeleted,
    createTime: message.createTime,
  }
}

/**
 * 三级沉淀等级：轻 / 深 / 时光。
 * 只在「已成念」的记忆上评级，未凝聚返回 null。
 */
export function sedimentOf(
  note: MemoryNoteRow,
  messageCount: number,
  insightCount: number,
): 'light' | 'deep' | 'time' | null {
  if (note.status !== NOTE_STATUS.CONDENSED) return null
  const diaryLength = (note.finalDiary ?? '').trim().length
  const emotionCount = (note.emotions ?? []).filter(Boolean).length
  if (messageCount >= 12 && insightCount >= 2 && emotionCount >= 2 && diaryLength >= 500) {
    return 'time'
  }
  if (messageCount >= 4 || emotionCount >= 2 || insightCount >= 1 || diaryLength >= 200) {
    return 'deep'
  }
  return 'light'
}

function listVo(
  note: MemoryNoteRow,
  messageCount: number,
  username: string | null,
  insightCount = 0,
  options: { mine?: boolean } = {},
) {
  return {
    id: note.id,
    userId: note.userId,
    username,
    coverPhoto: note.coverPhoto,
    coverThumb: note.coverThumb,
    autoTitle: note.autoTitle,
    diaryPreview: diaryPreview(note.finalDiary, 80),
    status: note.status,
    privacy: note.privacy ?? 1,
    kind: note.kind,
    sealedAt: note.sealedAt,
    emotions: joinEmotions(note.emotions),
    messageCount,
    sediment: sedimentOf(note, messageCount, insightCount),
    mine: options.mine ?? true,
    publishedArticleId: note.publishedArticleId,
    createTime: note.createTime,
    finishTime: note.finishTime,
  }
}

async function loadMessageCounts(ids: number[]) {
  if (ids.length === 0) return new Map<number, number>()
  const db = getDb()
  const rows = await db
    .select({
      memoryId: memoryMessage.memoryId,
      count: sql<number>`count(*)::int`,
    })
    .from(memoryMessage)
    .where(and(inArray(memoryMessage.memoryId, ids), eq(memoryMessage.isDeleted, 0)))
    .groupBy(memoryMessage.memoryId)
  return new Map(rows.map((row) => [row.memoryId, Number(row.count)]))
}

async function loadInsightCounts(ids: number[]) {
  if (ids.length === 0) return new Map<number, number>()
  const db = getDb()
  const rows = await db
    .select({
      memoryId: memoryInsight.memoryId,
      count: sql<number>`count(*)::int`,
    })
    .from(memoryInsight)
    .where(inArray(memoryInsight.memoryId, ids))
    .groupBy(memoryInsight.memoryId)
  return new Map(rows.map((row) => [row.memoryId, Number(row.count)]))
}

async function loadUsernames(notes: MemoryNoteRow[]) {
  const ids = [...new Set(notes.map((note) => note.userId))]
  if (ids.length === 0) return new Map<number, string>()
  const db = getDb()
  const rows = await db
    .select({ id: sysUser.id, nickname: sysUser.nickname, username: sysUser.username })
    .from(sysUser)
    .where(inArray(sysUser.id, ids))
  return new Map(rows.map((row) => [row.id, row.nickname?.trim() || row.username]))
}

/** 批量组装列表 VO（消息数 + 闪光点数用于三级沉淀评级） */
async function listVos(
  notes: MemoryNoteRow[],
  options: { showUsername?: boolean; viewerId?: number } = {},
) {
  const ids = notes.map((note) => note.id)
  const [counts, insights, usernames] = await Promise.all([
    loadMessageCounts(ids),
    loadInsightCounts(ids),
    options.showUsername ? loadUsernames(notes) : Promise.resolve(new Map<number, string>()),
  ])
  return notes.map((note) =>
    listVo(
      note,
      counts.get(note.id) ?? 0,
      usernames.get(note.userId) ?? null,
      insights.get(note.id) ?? 0,
      { mine: options.viewerId == null || note.userId === options.viewerId },
    ),
  )
}

async function toListPage(
  rows: MemoryNoteRow[],
  total: number,
  query: PageQuery,
  viewer: AuthUser,
) {
  return pageResult(
    await listVos(rows, {
      showUsername: viewer.role === 'ADMIN',
      viewerId: viewer.id,
    }),
    total,
    query,
  )
}

/** 分页列表（管理员可传 userId 查指定用户；不传查全部） */
export async function pageMemories(
  user: AuthUser,
  request: Request,
  query: PageQuery & { status?: number; order?: string; userId?: number | null; allowAll?: boolean },
) {
  const db = getDb()
  const conditions = await visibilityConditions(user, query.userId, request, query.allowAll === true)
  if (query.status !== undefined) conditions.push(eq(memoryNote.status, query.status))

  const where = and(...conditions)
  const order = query.order ?? 'create_desc'
  const orderBy =
    order === 'create_asc'
      ? asc(memoryNote.createTime)
      : order === 'finish_desc'
        ? desc(memoryNote.finishTime)
        : desc(memoryNote.createTime)

  const [totalRow, rows] = await Promise.all([
    db.select({ value: sql<number>`count(*)::int` }).from(memoryNote).where(where),
    db
      .select()
      .from(memoryNote)
      .where(where)
      .orderBy(orderBy)
      .limit(query.size)
      .offset(query.offset),
  ])

  return toListPage(rows, Number(totalRow[0]?.value ?? 0), query, user)
}

/** 全文搜索：标题 / 对话内容 / 日记正文 */
export async function searchMemories(
  user: AuthUser,
  request: Request,
  query: PageQuery & { keyword?: string; userId?: number | null; allowAll?: boolean },
) {
  const db = getDb()
  const conditions = await visibilityConditions(user, query.userId, request, query.allowAll === true)
  const keyword = query.keyword?.trim()

  if (keyword) {
    const pattern = `%${keyword}%`
    const hitIds = db
      .selectDistinct({ memoryId: memoryMessage.memoryId })
      .from(memoryMessage)
      .where(and(ilike(memoryMessage.content, pattern), eq(memoryMessage.isDeleted, 0)))

    conditions.push(
      or(
        ilike(memoryNote.autoTitle, pattern),
        ilike(memoryNote.finalDiary, pattern),
        inArray(memoryNote.id, hitIds),
      ) as SQL,
    )
  }

  const where = and(...conditions)
  const [totalRow, rows] = await Promise.all([
    db.select({ value: sql<number>`count(*)::int` }).from(memoryNote).where(where),
    db
      .select()
      .from(memoryNote)
      .where(where)
      .orderBy(desc(memoryNote.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])

  return toListPage(rows, Number(totalRow[0]?.value ?? 0), query, user)
}

/** 记忆详情：本人可读；管理员仅在前端管理端显式 scope=all 时可读他人非封存记忆 */
export async function memoryDetail(
  user: AuthUser,
  request: Request,
  memoryId: number,
  allowAll = false,
) {
  const db = getDb()
  const [note] = await db
    .select()
    .from(memoryNote)
    .where(and(eq(memoryNote.id, memoryId), eq(memoryNote.isDeleted, 0)))
    .limit(1)

  if (!note) throw new AppError(404, '记忆不存在')
  await requireReadable(note, user.id, request, allowAll)

  const messages = await db
    .select()
    .from(memoryMessage)
    .where(and(eq(memoryMessage.memoryId, memoryId), eq(memoryMessage.isDeleted, 0)))
    .orderBy(asc(memoryMessage.createTime))

  const insights = await loadInsightCounts([memoryId])

  return {
    note: {
      ...noteVo(note),
      sediment: sedimentOf(note, messages.length, insights.get(memoryId) ?? 0),
    },
    messages: messages.map(messageVo),
    messageCount: messages.length,
    relatedMemories: [],
  }
}

/** 用户统计（管理员不传 userId 时返回全站聚合） */
export async function memoryStat(user: AuthUser, targetUserId?: number | null, allowAll = false) {
  const db = getDb()
  const scope = resolveScope(user.role === 'ADMIN', user.id, targetUserId, allowAll)

  if (scope !== null) {
    const [stat] = await db
      .select()
      .from(memoryUserStat)
      .where(eq(memoryUserStat.userId, scope))
      .limit(1)
    return {
      continueDays: stat?.continueDays ?? 0,
      totalMemory: stat?.totalMemory ?? 0,
      lastRecordTime: stat?.lastRecordTime ?? null,
      chattingCount: await countChatting(scope),
    }
  }

  const [totalRow, chatting, userRow] = await Promise.all([
    db
      .select({ value: sql<number>`count(*)::int` })
      .from(memoryNote)
      .where(
        and(
          eq(memoryNote.status, NOTE_STATUS.CONDENSED),
          ne(memoryNote.privacy, PRIVACY_SEALED),
          eq(memoryNote.isDeleted, 0),
        ),
      ),
    countChatting(),
    db.select({ value: sql<number>`count(*)::int` }).from(memoryUserStat),
  ])

  return {
    continueDays: null,
    totalMemory: Number(totalRow[0]?.value ?? 0),
    lastRecordTime: null,
    chattingCount: chatting,
    userCount: Number(userRow[0]?.value ?? 0),
  }
}

/** 废弃记忆：状态置 4、删除向量、下架投影 */
export async function abandonMemory(user: AuthUser, memoryId: number) {
  const db = getDb()
  const [note] = await db
    .select()
    .from(memoryNote)
    .where(and(eq(memoryNote.id, memoryId), eq(memoryNote.isDeleted, 0)))
    .limit(1)
  if (!note) throw new AppError(404, '记忆不存在')
  if (note.userId !== user.id) {
    throw new AppError(403, '无权操作该记忆')
  }

  await db
    .update(memoryNote)
    .set({ status: NOTE_STATUS.ABANDONED, updateTime: new Date() })
    .where(eq(memoryNote.id, memoryId))
  await removeByMemoryId(note.userId, memoryId)
  await unpublish(note)
}

/** 编辑记忆（标题 / 情绪标签 / 正文） */
export async function updateMemory(
  user: AuthUser,
  request: Request,
  memoryId: number,
  input: { autoTitle?: string | null; emotions?: string[] | null; finalDiary?: string | null },
) {
  const db = getDb()
  const [note] = await db
    .select()
    .from(memoryNote)
    .where(and(eq(memoryNote.id, memoryId), eq(memoryNote.isDeleted, 0)))
    .limit(1)
  if (!note) throw new AppError(404, '记忆不存在')
  if (note.userId !== user.id) {
    throw new AppError(403, '无权操作该记忆')
  }
  await requireSealedAccess(note, request)

  const update: Partial<typeof memoryNote.$inferInsert> = {}
  if (input.autoTitle != null) {
    const title = input.autoTitle.trim()
    if (!title) throw new AppError(400, '标题不能为空')
    update.autoTitle = title.slice(0, 128)
  }
  if (input.emotions != null) {
    update.emotions = [...new Set(input.emotions.map((item) => item.trim()).filter(Boolean))].slice(0, 12)
  }
  if (input.finalDiary != null) {
    update.finalDiary = input.finalDiary
  }

  if (Object.keys(update).length > 0) {
    update.updateTime = new Date()
    await db.update(memoryNote).set(update).where(eq(memoryNote.id, memoryId))
  }

  if (input.finalDiary != null) {
    try {
      const titleNow = update.autoTitle ?? note.autoTitle ?? ''
      const emotionsNow = update.emotions ?? note.emotions ?? []
      const primaryEmotion = emotionsNow[0]?.trim() || null
      await storeEmbedding(
        note.userId,
        memoryId,
        titleNow,
        `${titleNow}\n${input.finalDiary}`,
        note.privacy ?? 1,
        primaryEmotion,
      )
    } catch (error) {
      console.warn('[memory] 编辑记忆后同步向量失败:', (error as Error).message)
    }
  }

  const [refreshed] = await db.select().from(memoryNote).where(eq(memoryNote.id, memoryId)).limit(1)
  if (refreshed) await syncFromNote(refreshed)
  return refreshed ? noteVo(refreshed) : null
}

/** 设置隐私等级：0 公开 / 1 私密 / 2 封存 */
export async function setMemoryPrivacy(
  user: AuthUser,
  request: Request,
  memoryId: number,
  privacy: number,
) {
  const db = getDb()
  const [note] = await db
    .select()
    .from(memoryNote)
    .where(and(eq(memoryNote.id, memoryId), eq(memoryNote.isDeleted, 0)))
    .limit(1)
  if (!note) throw new AppError(404, '记忆不存在')
  if (note.userId !== user.id) {
    throw new AppError(403, '无权操作该记忆')
  }
  if (!Number.isInteger(privacy) || privacy < 0 || privacy > 2) {
    throw new AppError(400, '隐私等级需为 0(公开)/1(私密)/2(封存)')
  }
  if (note.privacy === PRIVACY_SEALED) {
    await requireSealedAccess(note, request)
  }

  await db
    .update(memoryNote)
    .set({
      privacy,
      sealedAt: privacy === PRIVACY_SEALED && !note.sealedAt ? new Date() : note.sealedAt,
      updateTime: new Date(),
    })
    .where(eq(memoryNote.id, memoryId))

  await audit(user.id, memoryId, privacy, 'privacy_change', request)

  try {
    await db
      .update(memoryEmbedding)
      .set({ privacy })
      .where(and(eq(memoryEmbedding.userId, note.userId), eq(memoryEmbedding.memoryId, memoryId)))
  } catch (error) {
    console.warn('[memory] 同步向量隐私失败:', (error as Error).message)
  }

  const [refreshed] = await db.select().from(memoryNote).where(eq(memoryNote.id, memoryId)).limit(1)
  if (refreshed) await syncFromNote(refreshed)
  return refreshed ? noteVo(refreshed) : null
}

/** 情绪标签统计（封存不参与，避免泄漏） */
export async function emotionStats(user: AuthUser, targetUserId?: number | null, allowAll = false) {
  const db = getDb()
  const scope = resolveScope(user.role === 'ADMIN', user.id, targetUserId, allowAll)
  const conditions: SQL[] = [eq(memoryNote.isDeleted, 0), ne(memoryNote.privacy, PRIVACY_SEALED)]
  if (scope !== null) conditions.push(eq(memoryNote.userId, scope))

  const rows = await db
    .select({ emotions: memoryNote.emotions })
    .from(memoryNote)
    .where(and(...conditions))

  const counter = new Map<string, number>()
  for (const row of rows) {
    for (const tag of row.emotions ?? []) {
      const value = tag.trim()
      if (value) counter.set(value, (counter.get(value) ?? 0) + 1)
    }
  }

  return [...counter.entries()]
    .sort((a, b) => b[1] - a[1])
    .map(([emotion, count]) => ({ emotion, count }))
}

/** 时光轴：按 finish_time 年月聚合；未完成的记忆用 create_time 兜底，废弃的不展示 */
export async function memoryTimeline(
  user: AuthUser,
  request: Request,
  year?: number | null,
  month?: number | null,
) {
  const db = getDb()
  const conditions = await visibilityConditions(user, null, request)
  conditions.push(ne(memoryNote.status, NOTE_STATUS.ABANDONED))
  if (year) {
    conditions.push(
      sql`EXTRACT(YEAR FROM COALESCE(${memoryNote.finishTime}, ${memoryNote.createTime})) = ${year}`,
    )
  }
  if (month) {
    conditions.push(
      sql`EXTRACT(MONTH FROM COALESCE(${memoryNote.finishTime}, ${memoryNote.createTime})) = ${month}`,
    )
  }

  const notes = await db
    .select()
    .from(memoryNote)
    .where(and(...conditions))
    .orderBy(desc(sql`COALESCE(${memoryNote.finishTime}, ${memoryNote.createTime})`))

  const grouped = new Map<string, MemoryNoteRow[]>()
  for (const note of notes) {
    const date = note.finishTime ?? note.createTime
    if (!date) continue
    const key = `${date.getFullYear()}-${date.getMonth() + 1}`
    const list = grouped.get(key) ?? []
    list.push(note)
    grouped.set(key, list)
  }

  const timeline: Array<{
    year: number
    month: number
    count: number
    memories: ReturnType<typeof listVo>[]
  }> = []
  for (const [key, items] of grouped.entries()) {
    const [yearValue, monthValue] = key.split('-').map(Number)
    timeline.push({
      year: yearValue,
      month: monthValue,
      count: items.length,
      memories: await listVos(items, {}),
    })
  }
  return timeline
}

/** 那年今日：按月-日匹配所有年份 */
export async function memoriesOnThisDay(user: AuthUser, request: Request, date?: string | null) {
  let target = new Date()
  if (date?.trim()) {
    const parsed = new Date(`${date.trim()}T00:00:00`)
    if (Number.isNaN(parsed.getTime())) {
      throw new AppError(400, 'date 格式应为 yyyy-MM-dd')
    }
    target = parsed
  }

  const db = getDb()
  const conditions = await visibilityConditions(user, null, request)
  conditions.push(ne(memoryNote.status, NOTE_STATUS.ABANDONED))
  conditions.push(isNotNull(memoryNote.finishTime))
  conditions.push(sql`EXTRACT(MONTH FROM ${memoryNote.finishTime}) = ${target.getMonth() + 1}`)
  conditions.push(sql`EXTRACT(DAY FROM ${memoryNote.finishTime}) = ${target.getDate()}`)

  const notes = await db
    .select()
    .from(memoryNote)
    .where(and(...conditions))
    .orderBy(desc(memoryNote.finishTime))

  return listVos(notes, {})
}

// ==================== 公开读面 ====================

type PublicRow = {
  id: number
  userId: number
  title: string
  diary: string
  coverPhoto: string
  emotions: string[]
  finishTime: Date | null
  createTime: Date
}

async function toPublicVos(rows: PublicRow[]) {
  if (rows.length === 0) return []
  const db = getDb()
  const ids = [...new Set(rows.map((row) => row.userId))]
  const users = await db
    .select({ id: sysUser.id, nickname: sysUser.nickname, avatar: sysUser.avatar })
    .from(sysUser)
    .where(inArray(sysUser.id, ids))
  const userMap = new Map(users.map((item) => [item.id, item]))

  return rows.map((row) => {
    const author = userMap.get(row.userId)
    return {
      id: row.id,
      title: row.title,
      diary: row.diary,
      coverPhoto: row.coverPhoto,
      emotions: joinEmotions(row.emotions),
      finishTime: row.finishTime,
      createTime: row.createTime,
      authorNickname: author?.nickname?.trim() || '匿名',
      authorAvatar: author?.avatar ?? null,
    }
  })
}

function publicConditions(year?: number | null, month?: number | null, emotion?: string | null) {
  const conditions: SQL[] = [
    eq(memoryNote.isDeleted, 0),
    eq(memoryNote.privacy, 0),
    eq(memoryNote.status, NOTE_STATUS.CONDENSED),
  ]
  if (year) {
    conditions.push(sql`EXTRACT(YEAR FROM COALESCE(${memoryNote.finishTime}, ${memoryNote.createTime})) = ${year}`)
  }
  if (month) {
    conditions.push(sql`EXTRACT(MONTH FROM COALESCE(${memoryNote.finishTime}, ${memoryNote.createTime})) = ${month}`)
  }
  if (emotion?.trim()) {
    conditions.push(sql`${emotion.trim()} = ANY(${memoryNote.emotions})`)
  }
  return conditions
}

const publicSelect = {
  id: memoryNote.id,
  userId: memoryNote.userId,
  title: sql<string>`COALESCE(${memoryNote.autoTitle}, '')`,
  diary: sql<string>`LEFT(COALESCE(${memoryNote.finalDiary}, ''), 300)`,
  coverPhoto: memoryNote.coverPhoto,
  emotions: memoryNote.emotions,
  finishTime: sql<Date | null>`COALESCE(${memoryNote.finishTime}, ${memoryNote.createTime})`,
  createTime: memoryNote.createTime,
}

/** 公开记忆分页：未登录可读，只返回昵称/头像 */
export async function publicMemoryPage(
  current: number,
  size: number,
  year?: number | null,
  month?: number | null,
  emotion?: string | null,
) {
  const pageNo = Math.max(1, Number(current) || 1)
  const pageSize = size <= 0 ? 10 : Math.min(size, 50)
  const db = getDb()
  const where = and(...publicConditions(year, month, emotion))

  const [totalRow] = await db
    .select({ value: sql<number>`count(*)::int` })
    .from(memoryNote)
    .where(where)
  const total = Number(totalRow?.value ?? 0)
  if (total === 0) {
    return { records: [], total: 0, size: pageSize, current: pageNo, pages: 0 }
  }

  const rows = await db
    .select(publicSelect)
    .from(memoryNote)
    .where(where)
    .orderBy(desc(sql`COALESCE(${memoryNote.finishTime}, ${memoryNote.createTime})`))
    .limit(pageSize)
    .offset((pageNo - 1) * pageSize)

  return {
    records: await toPublicVos(rows),
    total,
    size: pageSize,
    current: pageNo,
    pages: Math.ceil(total / pageSize),
  }
}

/** 公开记忆详情：只允许 privacy=0，其余一律 404 */
export async function publicMemoryDetail(id: number) {
  const db = getDb()
  const [row] = await db
    .select({
      ...publicSelect,
      diary: sql<string>`COALESCE(${memoryNote.finalDiary}, '')`,
    })
    .from(memoryNote)
    .where(and(eq(memoryNote.id, id), eq(memoryNote.isDeleted, 0), eq(memoryNote.privacy, 0)))
    .limit(1)

  if (!row) throw new AppError(404, '公开记忆不存在')
  const [vo] = await toPublicVos([row])
  return vo
}

export { splitEmotions }
