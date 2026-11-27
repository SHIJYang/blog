import { and, asc, count, desc, eq, ilike, inArray, isNull, or, sql, type SQL } from 'drizzle-orm'
import { getDb } from '../db/client'
import {
  blogArticle,
  blogArticleCategory,
  blogArticleTag,
  blogCategory,
  blogTag,
  sysUser,
  type ArticleRow,
} from '../db/schema'
import { cached } from '../cache'
import { AppError } from '../http/result'
import { pageResult, type PageQuery } from '../http/pagination'

export type ArticleListQuery = PageQuery & {
  status?: number
  categoryId?: number
  tagId?: number
  keyword?: string
}

type Db = ReturnType<typeof getDb>

/**
 * 列表装配：固定 5 次批量查询，替代旧后端的 N+1（10 条 = 51 次往返）。
 */
async function assembleArticles(db: Db, rows: ArticleRow[]) {
  if (rows.length === 0) return []

  const articleIds = rows.map((row) => row.id)
  const authorIds = [...new Set(rows.map((row) => row.authorId))]

  const [authors, articleCategories, articleTags] = await Promise.all([
    db
      .select({ id: sysUser.id, nickname: sysUser.nickname })
      .from(sysUser)
      .where(inArray(sysUser.id, authorIds)),
    db
      .select()
      .from(blogArticleCategory)
      .where(inArray(blogArticleCategory.articleId, articleIds)),
    db.select().from(blogArticleTag).where(inArray(blogArticleTag.articleId, articleIds)),
  ])

  const categoryIds = [...new Set(articleCategories.map((row) => row.categoryId))]
  const tagIds = [...new Set(articleTags.map((row) => row.tagId))]

  const [categories, tags] = await Promise.all([
    categoryIds.length
      ? db
          .select()
          .from(blogCategory)
          .where(and(inArray(blogCategory.id, categoryIds), eq(blogCategory.isDeleted, 0)))
      : Promise.resolve([]),
    tagIds.length
      ? db
          .select()
          .from(blogTag)
          .where(and(inArray(blogTag.id, tagIds), eq(blogTag.isDeleted, 0)))
      : Promise.resolve([]),
  ])

  const authorMap = new Map(authors.map((author) => [author.id, author.nickname]))
  const categoryMap = new Map(categories.map((category) => [category.id, category]))
  const tagMap = new Map(tags.map((tag) => [tag.id, tag]))

  const categoriesByArticle = new Map<number, number[]>()
  for (const relation of articleCategories) {
    const list = categoriesByArticle.get(relation.articleId) ?? []
    list.push(relation.categoryId)
    categoriesByArticle.set(relation.articleId, list)
  }

  const tagsByArticle = new Map<number, number[]>()
  for (const relation of articleTags) {
    const list = tagsByArticle.get(relation.articleId) ?? []
    list.push(relation.tagId)
    tagsByArticle.set(relation.articleId, list)
  }

  return rows.map((article) => ({
    id: article.id,
    authorId: article.authorId,
    authorName: authorMap.get(article.authorId) ?? null,
    title: article.title,
    content: article.content,
    summary: article.summary,
    coverImage: article.coverImage,
    status: article.status,
    views: article.views,
    allowComment: article.allowComment,
    sourceMemoryId: article.sourceMemoryId,
    manualEdited: article.manualEdited,
    needsReview: article.needsReview,
    createTime: article.createTime,
    updateTime: article.updateTime,
    categories: (categoriesByArticle.get(article.id) ?? [])
      .map((id) => categoryMap.get(id))
      .filter((item) => item !== undefined),
    tags: (tagsByArticle.get(article.id) ?? [])
      .map((id) => tagMap.get(id))
      .filter((item) => item !== undefined),
  }))
}

/** 通用文章分页；status 不传则不过滤（管理端用） */
export async function queryArticlePage(query: ArticleListQuery) {
  const db = getDb()
  const conditions: SQL[] = [eq(blogArticle.isDeleted, 0)]

  if (query.status !== undefined) {
    conditions.push(eq(blogArticle.status, query.status))
  }
  if (query.categoryId !== undefined) {
    conditions.push(
      inArray(
        blogArticle.id,
        db
          .select({ articleId: blogArticleCategory.articleId })
          .from(blogArticleCategory)
          .where(eq(blogArticleCategory.categoryId, query.categoryId)),
      ),
    )
  }
  if (query.tagId !== undefined) {
    conditions.push(
      inArray(
        blogArticle.id,
        db
          .select({ articleId: blogArticleTag.articleId })
          .from(blogArticleTag)
          .where(eq(blogArticleTag.tagId, query.tagId)),
      ),
    )
  }
  if (query.keyword?.trim()) {
    const pattern = `%${query.keyword.trim()}%`
    conditions.push(
      or(ilike(blogArticle.title, pattern), ilike(blogArticle.content, pattern)) as SQL,
    )
  }

  const where = and(...conditions)

  const [totalRow, rows] = await Promise.all([
    db.select({ value: count() }).from(blogArticle).where(where),
    db
      .select()
      .from(blogArticle)
      .where(where)
      .orderBy(desc(blogArticle.createTime))
      .limit(query.size)
      .offset(query.offset),
  ])

  const records = await assembleArticles(db, rows)
  return pageResult(records, Number(totalRow[0]?.value ?? 0), query)
}

/** 公开列表：只出 status=1，进程内缓存 30s */
export async function listPublicArticlePage(query: Omit<ArticleListQuery, 'status'>) {
  const key = `public:articles:${query.current}:${query.size}:${query.categoryId ?? ''}:${query.tagId ?? ''}:${query.keyword ?? ''}`
  return cached(key, 30, () => queryArticlePage({ ...query, status: 1 }))
}

export async function getArticleDetail(id: number, incrementViews: boolean) {
  const db = getDb()
  const [article] = await db
    .select()
    .from(blogArticle)
    .where(and(eq(blogArticle.id, id), eq(blogArticle.isDeleted, 0)))
    .limit(1)

  if (!article) {
    throw new AppError(404, '文章不存在')
  }

  if (incrementViews && article.status === 1) {
    await db
      .update(blogArticle)
      .set({ views: sql`${blogArticle.views} + 1` })
      .where(eq(blogArticle.id, id))
    article.views += 1
  }

  const [vo] = await assembleArticles(db, [article])
  return vo
}

/** 公开详情：非公开文章不给正文，也不计浏览量 */
export async function getPublicArticleDetail(id: number) {
  const db = getDb()
  const [article] = await db
    .select()
    .from(blogArticle)
    .where(and(eq(blogArticle.id, id), eq(blogArticle.isDeleted, 0)))
    .limit(1)

  if (!article) {
    throw new AppError(404, '文章不存在')
  }
  if (article.status !== 1) {
    throw new AppError(403, '无权查看该文章')
  }

  await db
    .update(blogArticle)
    .set({ views: sql`${blogArticle.views} + 1` })
    .where(eq(blogArticle.id, id))
  article.views += 1

  const [vo] = await assembleArticles(db, [article])
  return vo
}

export async function listCategories() {
  const db = getDb()
  return db
    .select()
    .from(blogCategory)
    .where(eq(blogCategory.isDeleted, 0))
    .orderBy(asc(blogCategory.id))
}

export async function listTags() {
  const db = getDb()
  return db.select().from(blogTag).where(eq(blogTag.isDeleted, 0)).orderBy(asc(blogTag.id))
}
