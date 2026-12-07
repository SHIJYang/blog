import { and, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import {
  blogArticle,
  blogArticleCategory,
  blogCategory,
  memoryNote,
  type MemoryNoteRow,
} from '../../db/schema'
import { AppError } from '../../http/result'
import { chat } from '../ai/client'
import { cleanHtml, cleanToPlainText } from '../sanitize'
import { diaryPreview, NOTE_STATUS, PRIVACY_PUBLIC, PRIVACY_PRIVATE, PRIVACY_SEALED } from './common'
import { requireSealedAccess } from './pin'

/**
 * 记忆投影（对应旧后端 MemoryProjectionService）。
 * 记忆是源、博客文章是投影：privacy=0 立即投影为公开文章，离开 0 立即下架；
 * 人工编辑过的文章不覆盖正文，只置 needs_review=1。
 */
const MEMORY_CATEGORY = '记忆'

function dateHeaderTitle(note: MemoryNoteRow) {
  const date = note.finishTime ?? new Date()
  const value = new Intl.DateTimeFormat('zh-CN', {
    timeZone: 'Asia/Shanghai',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  })
    .format(date)
    .replace(/\//g, '-')
  return `记忆日记 ${value}`
}

function buildTitle(note: MemoryNoteRow) {
  return note.autoTitle?.trim() ? note.autoTitle : dateHeaderTitle(note)
}

function escapeHtml(value: string) {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
}

/** 纯文本日记 → HTML 段落（空行分段，Markdown 标题转 h2/h3） */
export function diaryToHtml(text: string | null | undefined) {
  if (!text?.trim()) return ''
  const paragraphs: string[] = []
  let current = ''

  const flush = () => {
    if (current) {
      paragraphs.push(`<p>${current}</p>`)
      current = ''
    }
  }

  for (const raw of text.replace(/\r\n/g, '\n').split('\n')) {
    const line = raw.trim()
    if (!line) {
      flush()
      continue
    }
    if (line.startsWith('### ')) {
      flush()
      paragraphs.push(`<h3>${escapeHtml(line.slice(4))}</h3>`)
    } else if (line.startsWith('## ')) {
      flush()
      paragraphs.push(`<h2>${escapeHtml(line.slice(3))}</h2>`)
    } else if (line.startsWith('# ')) {
      flush()
      paragraphs.push(`<h2>${escapeHtml(line.slice(2))}</h2>`)
    } else {
      if (current) current += ' '
      current += escapeHtml(line)
    }
  }
  flush()

  return paragraphs.join('\n')
}

async function generateSummary(note: MemoryNoteRow, plainText: string) {
  const fallback = diaryPreview(plainText, 150)
  if (!plainText.trim()) return fallback

  try {
    const prompt = `下面是一篇私人日记，请用一句话（不超过 60 字）概括它，保留最打动人的具体细节，语气温暖自然，不要开头写『日记』，不要引用原文，不要加标点号外符号。

日记标题：${note.autoTitle?.trim() ? note.autoTitle : '（无）'}
日记内容：
${plainText}`
    const summary = await chat(
      '你是拾光，温柔安静的日记整理者。你只负责把这篇日记凝练成一句自然的摘要，不评价、不升华、不编造。',
      [prompt],
      120,
      0.6,
    )
    const cleaned = summary.replace(/["'「」『』]/g, '').replace(/\s+/g, ' ').trim()
    if (!cleaned || cleaned.length > 80) return fallback
    return cleaned
  } catch (error) {
    console.warn('[memory] AI 摘要生成失败，降级截断:', (error as Error).message)
    return fallback
  }
}

export async function findBySourceMemoryId(memoryId: number) {
  const db = getDb()
  const [row] = await db
    .select()
    .from(blogArticle)
    .where(and(eq(blogArticle.sourceMemoryId, memoryId), eq(blogArticle.isDeleted, 0)))
    .limit(1)
  return row
}

async function attachMemoryCategory(articleId: number) {
  try {
    const db = getDb()
    let [category] = await db
      .select()
      .from(blogCategory)
      .where(and(eq(blogCategory.name, MEMORY_CATEGORY), eq(blogCategory.isDeleted, 0)))
      .limit(1)

    if (!category) {
      ;[category] = await db
        .insert(blogCategory)
        .values({ name: MEMORY_CATEGORY })
        .returning()
    }
    if (!category) return

    const [relation] = await db
      .select({ articleId: blogArticleCategory.articleId })
      .from(blogArticleCategory)
      .where(
        and(
          eq(blogArticleCategory.articleId, articleId),
          eq(blogArticleCategory.categoryId, category.id),
        ),
      )
      .limit(1)
    if (!relation) {
      await db.insert(blogArticleCategory).values({ articleId, categoryId: category.id })
    }
  } catch (error) {
    console.warn('[memory] 挂分类失败:', (error as Error).message)
  }
}

async function createArticle(note: MemoryNoteRow, useAiSummary: boolean) {
  const db = getDb()
  const safeContent = cleanHtml(diaryToHtml(note.finalDiary))
  const plainText = cleanToPlainText(safeContent)

  const [article] = await db
    .insert(blogArticle)
    .values({
      authorId: note.userId,
      title: buildTitle(note),
      content: safeContent,
      summary: useAiSummary ? await generateSummary(note, plainText) : diaryPreview(plainText, 150),
      coverImage: note.coverPhoto || null,
      status: 1,
      allowComment: 1,
      views: 0,
      sourceMemoryId: note.id,
      sourceRev: note.updateTime ?? new Date(),
      manualEdited: 0,
      needsReview: 0,
    })
    .returning({ id: blogArticle.id })

  if (!article) return null

  await attachMemoryCategory(article.id)
  // 只写关联字段，不碰 update_time（避免 sourceRev 水位抖动）
  await db
    .update(memoryNote)
    .set({ publishedArticleId: article.id })
    .where(eq(memoryNote.id, note.id))

  return article.id
}

async function updateArticle(existingId: number, note: MemoryNoteRow, useAiSummary: boolean) {
  const db = getDb()
  const safeContent = cleanHtml(diaryToHtml(note.finalDiary))
  const plainText = cleanToPlainText(safeContent)

  await db
    .update(blogArticle)
    .set({
      title: buildTitle(note),
      content: safeContent,
      summary: useAiSummary ? await generateSummary(note, plainText) : diaryPreview(plainText, 150),
      coverImage: note.coverPhoto || null,
      status: 1,
      sourceRev: note.updateTime ?? new Date(),
      needsReview: 0,
      updateTime: new Date(),
    })
    .where(eq(blogArticle.id, existingId))
}

/** 投影（幂等）。manual_edited=1 时不覆盖正文，只打 needs_review。 */
export async function project(note: MemoryNoteRow, useAiSummary: boolean): Promise<number | null> {
  if (note.status !== NOTE_STATUS.CONDENSED || !note.finalDiary?.trim()) return null

  const existing = await findBySourceMemoryId(note.id)
  if (!existing) return createArticle(note, useAiSummary)

  if (existing.manualEdited === 1) {
    if (existing.needsReview !== 1) {
      const db = getDb()
      await db
        .update(blogArticle)
        .set({ needsReview: 1, updateTime: new Date() })
        .where(eq(blogArticle.id, existing.id))
    }
    return existing.id
  }

  await updateArticle(existing.id, note, false)
  return existing.id
}

/** 下架投影（privacy 离开 0 时） */
export async function unpublish(note: MemoryNoteRow) {
  const existing = await findBySourceMemoryId(note.id)
  if (!existing) return
  if (existing.status === 1) {
    const db = getDb()
    await db
      .update(blogArticle)
      .set({ status: 0, updateTime: new Date() })
      .where(eq(blogArticle.id, existing.id))
  }
}

/** 记忆变更后的统一入口：公开则重投影，非公开则下架 */
export async function syncFromNote(note: MemoryNoteRow | null | undefined) {
  if (!note) return
  const privacy = note.privacy ?? PRIVACY_PRIVATE
  if (privacy !== PRIVACY_PUBLIC) {
    await unpublish(note)
    return
  }
  await project(note, false)
}

/** 手动发布（兼容旧入口）：等价于设为公开后投影 */
export async function publishMemory(request: Request, userId: number, isAdmin: boolean, memoryId: number) {
  const db = getDb()
  const [note] = await db
    .select()
    .from(memoryNote)
    .where(and(eq(memoryNote.id, memoryId), eq(memoryNote.isDeleted, 0)))
    .limit(1)

  if (!note) throw new AppError(404, '记忆不存在')
  if (note.userId !== userId && !isAdmin) throw new AppError(403, '无权操作他人的记忆')
  await requireSealedAccess(note, request)

  if (note.status !== NOTE_STATUS.CONDENSED) {
    throw new AppError(400, '只有已成念的日记才能发布为博客文章')
  }
  if (!note.finalDiary?.trim()) {
    throw new AppError(400, '日记内容为空，无法发布')
  }

  const [updated] = await db
    .update(memoryNote)
    .set({ privacy: PRIVACY_PUBLIC, updateTime: new Date() })
    .where(eq(memoryNote.id, memoryId))
    .returning()

  const articleId = updated ? await project(updated, true) : null
  if (!articleId) throw new AppError(500, '文章投影失败')
  return articleId
}

export async function getPublishedArticleId(memoryId: number, userId: number, isAdmin: boolean) {
  const db = getDb()
  const [note] = await db
    .select()
    .from(memoryNote)
    .where(and(eq(memoryNote.id, memoryId), eq(memoryNote.isDeleted, 0)))
    .limit(1)

  if (!note) throw new AppError(404, '记忆不存在')
  if (note.userId !== userId && !isAdmin) throw new AppError(403, '无权操作他人的记忆')

  const article = await findBySourceMemoryId(memoryId)
  // 只有已发布（status=1）的文章才算公开；AI 草稿（status=0）不算
  if (article && article.status === 1) return article.id
  return article ? null : (note.publishedArticleId ?? null)
}

export const memoryPrivacy = { PUBLIC: PRIVACY_PUBLIC, PRIVATE: PRIVACY_PRIVATE, SEALED: PRIVACY_SEALED }
