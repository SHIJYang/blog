import { and, asc, count, desc, eq, ilike, ne, notLike, or } from 'drizzle-orm'
import bcrypt from 'bcryptjs'
import { getDb } from '../db/client'
import {
  blogArticle,
  blogArticleCategory,
  blogArticleTag,
  blogCategory,
  blogComment,
  blogConfig,
  blogLink,
  blogTag,
  sysUser,
} from '../db/schema'
import { AppError } from '../http/result'
import { pageResult, type PageQuery } from '../http/pagination'
import type { AuthUser } from '../http/auth'
import { clearCache } from '../cache'
import { cleanHtml, cleanToPlainText } from './sanitize'
import { getArticleDetail, queryArticlePage } from './articles'
import { assertNotLastAdmin, assertPasswordStrength, resetPasswordByAdmin } from './user'

type ArticleInput = {
  // 可选项都带 null：前端表单未填时提交 null，语义等同 undefined
  id?: number | null
  title: string
  content: string
  summary?: string | null
  coverImage?: string | null
  status: number
  allowComment?: number | null
  categoryIds?: number[] | null
  tagIds?: number[] | null
}

function summarize(content: string, summary?: string | null) {
  if (summary?.trim()) return summary.trim()
  const plain = cleanToPlainText(content)
  return plain.length > 150 ? `${plain.slice(0, 150)}...` : plain
}

async function replaceRelations(
  articleId: number,
  categoryIds?: number[] | null,
  tagIds?: number[] | null,
) {
  const db = getDb()
  await db.delete(blogArticleCategory).where(eq(blogArticleCategory.articleId, articleId))
  await db.delete(blogArticleTag).where(eq(blogArticleTag.articleId, articleId))

  const categories = [...new Set(categoryIds ?? [])]
  const tags = [...new Set(tagIds ?? [])]
  if (categories.length) {
    await db
      .insert(blogArticleCategory)
      .values(categories.map((categoryId) => ({ articleId, categoryId })))
  }
  if (tags.length) {
    await db.insert(blogArticleTag).values(tags.map((tagId) => ({ articleId, tagId })))
  }
}

export async function saveArticle(input: ArticleInput, user: AuthUser) {
  const db = getDb()
  const content = cleanHtml(input.content)

  const articleId = await db.transaction(async (tx) => {
    const [row] = await tx
      .insert(blogArticle)
      .values({
        authorId: user.id,
        title: input.title,
        content,
        summary: summarize(content, input.summary),
        coverImage: input.coverImage ?? null,
        status: input.status,
        allowComment: input.allowComment ?? 1,
        views: 0,
      })
      .returning({ id: blogArticle.id })

    if (!row) throw new AppError(500, '文章保存失败')
    return row.id
  })

  await replaceRelations(articleId, input.categoryIds, input.tagIds)
  clearCache('public:articles')
  return articleId
}

export async function updateArticle(input: ArticleInput, user: AuthUser) {
  if (!input.id) throw new AppError(400, '文章 ID 不能为空')

  const db = getDb()
  const [article] = await db
    .select({ id: blogArticle.id, authorId: blogArticle.authorId })
    .from(blogArticle)
    .where(and(eq(blogArticle.id, input.id), eq(blogArticle.isDeleted, 0)))
    .limit(1)

  if (!article) throw new AppError(404, '文章不存在')
  if (article.authorId !== user.id && user.role !== 'ADMIN') {
    throw new AppError(403, '您无权修改他人的文章')
  }

  const content = cleanHtml(input.content)
  await db
    .update(blogArticle)
    .set({
      title: input.title,
      content,
      summary: summarize(content, input.summary),
      coverImage: input.coverImage ?? null,
      status: input.status,
      allowComment: input.allowComment ?? 1,
      manualEdited: 1,
      updateTime: new Date(),
    })
    .where(eq(blogArticle.id, input.id))

  await replaceRelations(input.id, input.categoryIds, input.tagIds)
  clearCache('public:articles')
}

export async function deleteArticle(id: number) {
  const db = getDb()
  await db
    .update(blogArticle)
    .set({ isDeleted: 1, updateTime: new Date() })
    .where(eq(blogArticle.id, id))
  clearCache('public:articles')
}

export { getArticleDetail, queryArticlePage }

// ==================== 分类 / 标签 / 友链 ====================

export type TaxonomyInput = { id?: number | null; name: string; description?: string | null }

async function ensureUniqueName(table: 'category' | 'tag', name: string, excludeId?: number) {
  const db = getDb()
  if (table === 'category') {
    const [row] = await db
      .select({ id: blogCategory.id })
      .from(blogCategory)
      .where(and(eq(blogCategory.name, name), eq(blogCategory.isDeleted, 0)))
      .limit(1)
    if (row && row.id !== excludeId) throw new AppError(400, '分类名称已存在')
  } else {
    const [row] = await db
      .select({ id: blogTag.id })
      .from(blogTag)
      .where(and(eq(blogTag.name, name), eq(blogTag.isDeleted, 0)))
      .limit(1)
    if (row && row.id !== excludeId) throw new AppError(400, '标签名称已存在')
  }
}

export async function pageCategories(query: PageQuery, keyword?: string) {
  const db = getDb()
  const where = and(
    eq(blogCategory.isDeleted, 0),
    keyword?.trim() ? ilike(blogCategory.name, `%${keyword.trim()}%`) : undefined,
  )
  const [totalRow, rows] = await Promise.all([
    db.select({ value: count() }).from(blogCategory).where(where),
    db
      .select()
      .from(blogCategory)
      .where(where)
      .orderBy(desc(blogCategory.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])
  return pageResult(rows, Number(totalRow[0]?.value ?? 0), query)
}

export async function saveCategory(input: TaxonomyInput) {
  await ensureUniqueName('category', input.name)
  const db = getDb()
  await db.insert(blogCategory).values({ name: input.name, description: input.description ?? null })
  clearCache('public:categories')
}

export async function updateCategory(input: TaxonomyInput) {
  if (!input.id) throw new AppError(400, '分类 ID 不能为空')
  await ensureUniqueName('category', input.name, input.id)
  const db = getDb()
  await db
    .update(blogCategory)
    .set({ name: input.name, description: input.description ?? null, updateTime: new Date() })
    .where(eq(blogCategory.id, input.id))
  clearCache('public:categories')
  clearCache('public:articles')
}

export async function deleteCategory(id: number) {
  const db = getDb()
  await db
    .update(blogCategory)
    .set({ isDeleted: 1, updateTime: new Date() })
    .where(eq(blogCategory.id, id))
  clearCache('public:categories')
  clearCache('public:articles')
}

export async function pageTags(query: PageQuery, keyword?: string) {
  const db = getDb()
  const where = and(
    eq(blogTag.isDeleted, 0),
    keyword?.trim() ? ilike(blogTag.name, `%${keyword.trim()}%`) : undefined,
  )
  const [totalRow, rows] = await Promise.all([
    db.select({ value: count() }).from(blogTag).where(where),
    db
      .select()
      .from(blogTag)
      .where(where)
      .orderBy(desc(blogTag.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])
  return pageResult(rows, Number(totalRow[0]?.value ?? 0), query)
}

export async function saveTag(input: TaxonomyInput) {
  await ensureUniqueName('tag', input.name)
  const db = getDb()
  await db.insert(blogTag).values({ name: input.name })
  clearCache('public:tags')
}

export async function updateTag(input: TaxonomyInput) {
  if (!input.id) throw new AppError(400, '标签 ID 不能为空')
  await ensureUniqueName('tag', input.name, input.id)
  const db = getDb()
  await db
    .update(blogTag)
    .set({ name: input.name, updateTime: new Date() })
    .where(eq(blogTag.id, input.id))
  clearCache('public:tags')
  clearCache('public:articles')
}

export async function deleteTag(id: number) {
  const db = getDb()
  await db.update(blogTag).set({ isDeleted: 1, updateTime: new Date() }).where(eq(blogTag.id, id))
  clearCache('public:tags')
  clearCache('public:articles')
}

export type LinkInput = {
  id?: number | null
  name: string
  url: string
  logo?: string | null
  description?: string | null
  sort?: number | null
  status?: number | null
}

export async function pageLinks(query: PageQuery, keyword?: string) {
  const db = getDb()
  const kw = keyword?.trim()
  const where = and(
    eq(blogLink.isDeleted, 0),
    kw ? or(ilike(blogLink.name, `%${kw}%`), ilike(blogLink.url, `%${kw}%`)) : undefined,
  )
  const [totalRow, rows] = await Promise.all([
    db.select({ value: count() }).from(blogLink).where(where),
    db
      .select()
      .from(blogLink)
      .where(where)
      .orderBy(desc(blogLink.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])
  return pageResult(rows, Number(totalRow[0]?.value ?? 0), query)
}

export async function saveLink(input: LinkInput) {
  const db = getDb()
  await db.insert(blogLink).values({
    name: input.name,
    url: input.url,
    logo: input.logo ?? null,
    description: input.description ?? null,
    sort: input.sort ?? 0,
    status: input.status ?? 1,
  })
  clearCache('public:links')
}

export async function updateLink(input: LinkInput) {
  if (!input.id) throw new AppError(400, '友链 ID 不能为空')
  const db = getDb()
  await db
    .update(blogLink)
    .set({
      name: input.name,
      url: input.url,
      logo: input.logo ?? null,
      description: input.description ?? null,
      sort: input.sort ?? 0,
      status: input.status ?? 1,
      updateTime: new Date(),
    })
    .where(eq(blogLink.id, input.id))
  clearCache('public:links')
}

export async function deleteLink(id: number) {
  const db = getDb()
  await db.update(blogLink).set({ isDeleted: 1, updateTime: new Date() }).where(eq(blogLink.id, id))
  clearCache('public:links')
}

// ==================== 评论 ====================

export async function pageComments(
  query: PageQuery,
  filters: { articleId?: number; status?: number; keyword?: string },
) {
  const db = getDb()
  const kw = filters.keyword?.trim()
  const where = and(
    eq(blogComment.isDeleted, 0),
    filters.articleId !== undefined ? eq(blogComment.articleId, filters.articleId) : undefined,
    filters.status !== undefined ? eq(blogComment.status, filters.status) : undefined,
    kw
      ? or(ilike(blogComment.nickname, `%${kw}%`), ilike(blogComment.content, `%${kw}%`))
      : undefined,
  )
  const [totalRow, rows] = await Promise.all([
    db.select({ value: count() }).from(blogComment).where(where),
    db
      .select()
      .from(blogComment)
      .where(where)
      .orderBy(desc(blogComment.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])
  return pageResult(rows, Number(totalRow[0]?.value ?? 0), query)
}

export async function updateCommentStatus(id: number, status: number) {
  const db = getDb()
  await db.update(blogComment).set({ status }).where(eq(blogComment.id, id))
}

export async function deleteComment(id: number) {
  const db = getDb()
  await db.update(blogComment).set({ isDeleted: 1 }).where(eq(blogComment.id, id))
}

// ==================== 配置 ====================

/** 由 AI 中心/人设系统维护的内部配置，不在站点配置列表里暴露/编辑 */
const INTERNAL_CONFIG_KEY = 'ai.agent.config'
const INTERNAL_CONFIG_PATTERNS = ['ai.agent.%', 'ai.user_persona.%']

function isInternalConfigKey(key: string): boolean {
  return (
    key === INTERNAL_CONFIG_KEY ||
    key === 'ai.personas' ||
    key.startsWith('ai.agent.') ||
    key.startsWith('ai.user_persona.')
  )
}

function internalConfigFilter() {
  return and(
    ne(blogConfig.configKey, INTERNAL_CONFIG_KEY),
    ne(blogConfig.configKey, 'ai.personas'),
    ...INTERNAL_CONFIG_PATTERNS.map((pattern) => notLike(blogConfig.configKey, pattern)),
  )
}

export async function listAllConfigs() {
  const db = getDb()
  return db
    .select()
    .from(blogConfig)
    .where(and(eq(blogConfig.isDeleted, 0), internalConfigFilter()))
    .orderBy(asc(blogConfig.createTime))
}

export async function pageConfigs(query: PageQuery, keyword?: string) {
  const db = getDb()
  const kw = keyword?.trim()
  const where = and(
    eq(blogConfig.isDeleted, 0),
    internalConfigFilter(),
    kw
      ? or(ilike(blogConfig.configKey, `%${kw}%`), ilike(blogConfig.configName, `%${kw}%`))
      : undefined,
  )
  const [totalRow, rows] = await Promise.all([
    db.select({ value: count() }).from(blogConfig).where(where),
    db
      .select()
      .from(blogConfig)
      .where(where)
      .orderBy(desc(blogConfig.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])
  return pageResult(rows, Number(totalRow[0]?.value ?? 0), query)
}

export async function getConfigValueByKey(key: string) {
  const db = getDb()
  const [row] = await db
    .select({ value: blogConfig.configValue })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, key), eq(blogConfig.isDeleted, 0)))
    .limit(1)
  return row?.value ?? null
}

export type ConfigInput = {
  configKey: string
  configValue?: string
  configName: string
  isPublic?: number
}

export async function saveConfig(input: ConfigInput) {
  const db = getDb()
  if (isInternalConfigKey(input.configKey)) {
    throw new AppError(400, '该配置由 AI 中心维护，不能在此修改')
  }
  const [existing] = await db
    .select({ id: blogConfig.id })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, input.configKey), eq(blogConfig.isDeleted, 0)))
    .limit(1)
  if (existing) throw new AppError(400, '配置键已存在')

  await db.insert(blogConfig).values({
    configKey: input.configKey,
    configValue: cleanHtml(input.configValue ?? ''),
    configName: input.configName,
    isPublic: input.isPublic ?? 1,
  })
  clearCache('public:configs')
}

export async function updateConfig(input: ConfigInput) {
  const db = getDb()
  const [existing] = await db
    .select({ id: blogConfig.id })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, input.configKey), eq(blogConfig.isDeleted, 0)))
    .limit(1)
  if (!existing) throw new AppError(404, '配置键不存在')

  await db
    .update(blogConfig)
    .set({
      configName: input.configName,
      configValue: cleanHtml(input.configValue ?? ''),
      isPublic: input.isPublic ?? 1,
      updateTime: new Date(),
    })
    .where(eq(blogConfig.id, existing.id))
  clearCache('public:configs')
}

export async function deleteConfig(id: number) {
  const db = getDb()
  await db
    .update(blogConfig)
    .set({ isDeleted: 1, updateTime: new Date() })
    .where(eq(blogConfig.id, id))
  clearCache('public:configs')
}

// ==================== 用户 ====================

const userSafeColumns = {
  id: sysUser.id,
  username: sysUser.username,
  nickname: sysUser.nickname,
  email: sysUser.email,
  avatar: sysUser.avatar,
  role: sysUser.role,
  status: sysUser.status,
  isDeleted: sysUser.isDeleted,
  // 登录审计：管理端列表展示"最近活跃"，也方便判断僵尸账号
  lastLoginTime: sysUser.lastLoginTime,
  loginLockedUntil: sysUser.loginLockedUntil,
  createTime: sysUser.createTime,
  updateTime: sysUser.updateTime,
}

export async function pageUsers(query: PageQuery, keyword?: string) {
  const db = getDb()
  const kw = keyword?.trim()
  const where = and(
    eq(sysUser.isDeleted, 0),
    kw ? or(ilike(sysUser.username, `%${kw}%`), ilike(sysUser.nickname, `%${kw}%`)) : undefined,
  )
  const [totalRow, rows] = await Promise.all([
    db.select({ value: count() }).from(sysUser).where(where),
    db
      .select(userSafeColumns)
      .from(sysUser)
      .where(where)
      .orderBy(desc(sysUser.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])
  return pageResult(rows, Number(totalRow[0]?.value ?? 0), query)
}

export async function getUserById(id: number) {
  const db = getDb()
  const [row] = await db.select(userSafeColumns).from(sysUser).where(eq(sysUser.id, id)).limit(1)
  return row ?? null
}

export type UserInput = {
  id?: number | null
  username?: string | null
  password?: string | null
  nickname?: string | null
  email?: string | null
  avatar?: string | null
  role?: string | null
  status?: number | null
}

export async function createUser(input: UserInput) {
  if (!input.username?.trim()) throw new AppError(400, '用户名不能为空')
  if (!input.password?.trim()) throw new AppError(400, '密码不能为空')
  assertPasswordStrength(input.password.trim())

  const db = getDb()
  const [conflict] = await db
    .select({ id: sysUser.id })
    .from(sysUser)
    .where(
      and(
        eq(sysUser.isDeleted, 0),
        or(eq(sysUser.username, input.username), eq(sysUser.email, input.email ?? '')),
      ),
    )
    .limit(1)
  if (conflict) throw new AppError(400, '用户名或邮箱已存在')

  await db.insert(sysUser).values({
    username: input.username,
    password: await bcrypt.hash(input.password, 10),
    nickname: input.nickname ?? input.username,
    email: input.email ?? '',
    avatar: input.avatar ?? null,
    role: input.role ?? 'READER',
    status: input.status ?? 1,
  })
}

export async function updateUser(input: UserInput, operatorId: number) {
  if (!input.id) throw new AppError(400, '用户 ID 不能为空')
  const db = getDb()

  const [target] = await db
    .select({ role: sysUser.role, status: sysUser.status })
    .from(sysUser)
    .where(and(eq(sysUser.id, input.id), eq(sysUser.isDeleted, 0)))
    .limit(1)
  if (!target) throw new AppError(404, '用户不存在')

  const isSelf = input.id === operatorId

  // 自己改自己的角色/状态最容易把自己锁在后台外面，直接禁止（改昵称头像不受影响）
  if (isSelf && input.role != null && input.role !== target.role) {
    throw new AppError(400, '不能修改自己的角色，请让其他管理员操作')
  }
  if (isSelf && input.status != null && input.status !== 1) {
    throw new AppError(400, '不能禁用自己的账号')
  }

  // 降级或禁用最后一个可用管理员 → 后台将无人可进
  const demoting = input.role != null && target.role === 'ADMIN' && input.role !== 'ADMIN'
  const disabling = input.status === 0 && target.status === 1
  if (demoting || disabling) {
    await assertNotLastAdmin(input.id)
  }

  const patch: Partial<typeof sysUser.$inferInsert> = { updateTime: new Date() }
  // 表单里 null 表示"这项没填"，等同不传，不能拿去覆盖已有值
  if (input.nickname != null) patch.nickname = input.nickname
  if (input.email != null) patch.email = input.email
  if (input.avatar != null) patch.avatar = input.avatar
  if (input.role != null) patch.role = input.role
  if (input.status != null) patch.status = input.status

  await db.update(sysUser).set(patch).where(eq(sysUser.id, input.id))

  // 管理员填了密码 = 重置该用户密码（此前这里被静默忽略，前端提示"不修改请留空"形同虚设）
  if (input.password?.trim()) {
    await resetPasswordByAdmin(input.id, input.password.trim())
  }
}

export async function deleteUser(id: number, operatorId: number) {
  if (id === operatorId) throw new AppError(400, '不能删除当前登录的账号')
  await assertNotLastAdmin(id)

  const db = getDb()
  await db
    .update(sysUser)
    .set({ isDeleted: 1, updateTime: new Date() })
    .where(eq(sysUser.id, id))
}
