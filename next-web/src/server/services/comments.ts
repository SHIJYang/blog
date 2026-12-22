import { and, asc, count, desc, eq, inArray, isNull } from 'drizzle-orm'
import { getDb } from '../db/client'
import { blogComment, blogCommentLike, sysUser } from '../db/schema'
import { AppError } from '../http/result'
import { pageResult, type PageQuery } from '../http/pagination'
import type { AuthUser } from '../http/auth'
import { cleanHtml } from './sanitize'

type CommentVo = {
  id: number
  articleId: number
  userId: number | null
  nickname: string
  email: string
  website: string | null
  content: string
  parentId: number | null
  parentNickname: string | null
  rootId: number | null
  avatar: string | null
  likes: number
  liked: boolean
  createTime: Date
  replies: CommentVo[]
}

function toVo(
  row: typeof blogComment.$inferSelect,
  avatarMap: Map<number, string | null>,
  nicknameMap: Map<number, string>,
  likesMap: Map<number, number>,
  likedSet: Set<number>,
  replies: CommentVo[] = [],
): CommentVo {
  return {
    id: row.id,
    articleId: row.articleId,
    userId: row.userId,
    nickname: row.nickname,
    email: row.email,
    website: row.website,
    content: row.content,
    parentId: row.parentId,
    parentNickname: row.parentId ? (nicknameMap.get(row.parentId) ?? null) : null,
    rootId: row.rootId,
    avatar: row.userId ? (avatarMap.get(row.userId) ?? null) : null,
    likes: likesMap.get(row.id) ?? 0,
    liked: likedSet.has(row.id),
    createTime: row.createTime,
    replies,
  }
}

/** 点赞访客键：登录用户按用户维度，游客按 IP 维度（同一访客对同一条评论只计一次） */
export function commentVisitorKey(user: AuthUser | null, ip: string | null): string {
  if (user) return `u:${user.id}`
  return `ip:${ip ?? 'unknown'}`
}

/** 两级平铺：一级按时间倒序分页，二级按时间正序全部返回 */
export async function listCommentPage(
  articleId: number,
  query: PageQuery,
  visitorKey: string | null = null,
) {
  const db = getDb()

  const rootWhere = and(
    eq(blogComment.articleId, articleId),
    isNull(blogComment.rootId),
    eq(blogComment.status, 1),
    eq(blogComment.isDeleted, 0),
  )

  const [totalRow, rootRows] = await Promise.all([
    db.select({ value: count() }).from(blogComment).where(rootWhere),
    db
      .select()
      .from(blogComment)
      .where(rootWhere)
      .orderBy(desc(blogComment.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])

  const total = Number(totalRow[0]?.value ?? 0)
  if (rootRows.length === 0) {
    return pageResult<CommentVo>([], total, query)
  }

  const rootIds = rootRows.map((row) => row.id)
  const childRows = await db
    .select()
    .from(blogComment)
    .where(
      and(
        inArray(blogComment.rootId, rootIds),
        eq(blogComment.status, 1),
        eq(blogComment.isDeleted, 0),
      ),
    )
    .orderBy(asc(blogComment.createTime))

  const userIds = [...new Set([...rootRows, ...childRows].map((row) => row.userId))]
    .filter((id): id is number => id !== null)

  const users = userIds.length
    ? await db
        .select({ id: sysUser.id, avatar: sysUser.avatar })
        .from(sysUser)
        .where(inArray(sysUser.id, userIds))
    : []

  const avatarMap = new Map(users.map((user) => [user.id, user.avatar]))
  const nicknameMap = new Map<number, string>()
  for (const row of [...rootRows, ...childRows]) {
    nicknameMap.set(row.id, row.nickname)
  }

  // 点赞数按评论聚合；likedSet 仅标记当前访客点过赞的评论
  const allIds = [...rootRows, ...childRows].map((row) => row.id)
  const likeRows = await db
    .select({ commentId: blogCommentLike.commentId, value: count() })
    .from(blogCommentLike)
    .where(inArray(blogCommentLike.commentId, allIds))
    .groupBy(blogCommentLike.commentId)
  const likesMap = new Map(likeRows.map((row) => [row.commentId, Number(row.value)]))
  const likedRows = visitorKey
    ? await db
        .select({ commentId: blogCommentLike.commentId })
        .from(blogCommentLike)
        .where(
          and(
            inArray(blogCommentLike.commentId, allIds),
            eq(blogCommentLike.visitorKey, visitorKey),
          ),
        )
    : []
  const likedSet = new Set(likedRows.map((row) => row.commentId))

  const childrenByRoot = new Map<number, CommentVo[]>()
  for (const child of childRows) {
    if (child.rootId === null) continue
    const list = childrenByRoot.get(child.rootId) ?? []
    list.push(toVo(child, avatarMap, nicknameMap, likesMap, likedSet))
    childrenByRoot.set(child.rootId, list)
  }

  const records = rootRows.map((root) =>
    toVo(root, avatarMap, nicknameMap, likesMap, likedSet, childrenByRoot.get(root.id) ?? []),
  )

  return pageResult(records, total, query)
}

/** 切换点赞：已点则取消，未点则新增；返回最新点赞数与当前访客状态 */
export async function toggleCommentLike(commentId: number, visitorKey: string) {
  const db = getDb()

  const [comment] = await db
    .select({ id: blogComment.id })
    .from(blogComment)
    .where(
      and(
        eq(blogComment.id, commentId),
        eq(blogComment.status, 1),
        eq(blogComment.isDeleted, 0),
      ),
    )
    .limit(1)
  if (!comment) {
    throw new AppError(404, '评论不存在或不可点赞')
  }

  const inserted = await db
    .insert(blogCommentLike)
    .values({ commentId, visitorKey })
    .onConflictDoNothing()
    .returning({ id: blogCommentLike.id })

  let liked = inserted.length > 0
  if (!liked) {
    await db
      .delete(blogCommentLike)
      .where(
        and(
          eq(blogCommentLike.commentId, commentId),
          eq(blogCommentLike.visitorKey, visitorKey),
        ),
      )
    liked = false
  }

  const [totalRow] = await db
    .select({ value: count() })
    .from(blogCommentLike)
    .where(eq(blogCommentLike.commentId, commentId))

  return { liked, likes: Number(totalRow?.value ?? 0) }
}

const SENSITIVE_WORDS = ['广告推广', '刷单', '代孕', '违禁品', '翻墙']

function countOccurrences(source: string, target: string) {
  let count = 0
  let index = 0
  while ((index = source.indexOf(target, index)) !== -1) {
    count += 1
    index += target.length
  }
  return count
}

function autoAudit(content: string, nickname: string, website: string | null, registered: boolean) {
  if (registered) return 1

  for (const word of SENSITIVE_WORDS) {
    if (content.includes(word) || nickname.includes(word)) return 0
  }

  const links = countOccurrences(content, 'http://') + countOccurrences(content, 'https://')
  if (links > 1) return 0

  if (website) {
    const pattern = /^(https?:\/\/)?([a-zA-Z0-9.\-]+)\.([a-zA-Z]{2,6})(:[0-9]{1,5})?(\/.*)?$/
    if (!pattern.test(website)) return 0
  }

  return 1
}

export type CreateCommentInput = {
  articleId: number
  nickname?: string
  email?: string
  website?: string
  content: string
  parentId?: number
  ipAddress?: string
}

export async function createComment(input: CreateCommentInput, user: AuthUser | null) {
  const db = getDb()

  let userId: number | null = null
  let nickname = input.nickname?.trim() ?? ''
  let email = input.email?.trim() ?? ''

  if (user) {
    userId = user.id
    nickname = user.nickname
    email = user.email
  } else if (!nickname || !email) {
    throw new AppError(400, '游客发布评论必须填写昵称及有效的电子邮箱')
  }

  let rootId: number | null = null
  if (input.parentId !== undefined) {
    const [parent] = await db
      .select({ id: blogComment.id, rootId: blogComment.rootId })
      .from(blogComment)
      .where(and(eq(blogComment.id, input.parentId), eq(blogComment.isDeleted, 0)))
      .limit(1)

    if (!parent) {
      throw new AppError(400, '回复的目标评论已失效或不存在')
    }
    rootId = parent.rootId ?? parent.id
  }

  const content = cleanHtml(input.content)
  const status = autoAudit(content, nickname, input.website?.trim() ?? null, user !== null)

  await db.insert(blogComment).values({
    articleId: input.articleId,
    userId,
    nickname,
    email,
    website: input.website?.trim() || null,
    content,
    parentId: input.parentId ?? null,
    rootId,
    status,
    ipAddress: input.ipAddress ?? null,
  })
}
