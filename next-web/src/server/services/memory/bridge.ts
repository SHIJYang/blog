import { and, eq, gte } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { blogArticle, memoryNote, type ArticleRow, type MemoryNoteRow } from '../../db/schema'
import { AppError } from '../../http/result'
import type { AuthUser } from '../../http/auth'
import { chat } from '../ai/client'
import { isAgentSkillEnabled } from '../ai/settings'
import { resolveSkillPrompt } from '../ai/skills'
import { cleanHtml, cleanToPlainText } from '../sanitize'
import {
  NOTE_KIND,
  NOTE_STATUS,
  PRIVACY_PRIVATE,
  PRIVACY_PUBLIC,
  diaryPreview,
  formatDiary,
  truncate,
} from './common'
import { diaryToHtml, findBySourceMemoryId } from './projection'
import { ensureStat } from './stat'
import { storeEmbedding } from './vector'

/**
 * 记忆 ↔ 文章双向联动：
 * - 私念转公文：私密日记 → AI 提炼公开稿 → blog_article 草稿（status=0）。
 * - 公文映私念：本人公开文章 → AI 提炼创作心境 → 私密记忆（kind=3）。
 */

const SEGMENT_MARKERS = ['标题', '摘要', '正文', '情绪'] as const

function parseSegments(text: string) {
  const parts: Record<string, string> = {}
  for (const marker of SEGMENT_MARKERS) {
    const token = `【${marker}】`
    const start = text.indexOf(token)
    if (start < 0) continue
    const from = start + token.length
    let end = text.length
    for (const other of SEGMENT_MARKERS) {
      const index = text.indexOf(`【${other}】`, from)
      if (index >= 0 && index < end) end = index
    }
    parts[marker] = text.slice(from, end).trim()
  }
  return parts
}

function parseEmotions(raw: string | undefined) {
  if (!raw) return [] as string[]
  const values = raw
    .replace(/[【】]/g, '')
    .split(/[，,、;；/\s]+/)
    .map((item) => item.trim())
    .filter((item) => item && item.length <= 8)
  return [...new Set(values)].slice(0, 3)
}

async function getOwnedNote(user: AuthUser, memoryId: number) {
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
  return note
}

/** AI 把私密日记改写成可公开发表的稿子；失败时降级为原标题 + 原文 */
async function generatePublicDraft(note: MemoryNoteRow, userId: number) {
  const title = note.autoTitle?.trim() || '一段时光'
  const diary = (note.finalDiary ?? '').trim()
  try {
    if (!(await isAgentSkillEnabled('shiguang.private_to_public'))) {
      throw new Error('私念转公文已在后台停用')
    }
    const systemPrompt = await resolveSkillPrompt(
      'shiguang.private_to_public',
      '你是博客编辑，擅长把私人日记改写成适合公开发表的短文。' +
        '保留真实细节与情绪，去掉过于私密的人名、地址与隐私信息；不升华、不鸡汤、不加结尾总结。' +
        '严格按下面的格式输出，不要输出别的解释：\n' +
        '【标题】一句话标题（不超过 24 字）\n【摘要】一句话摘要（不超过 60 字）\n【正文】300~800 字正文',
      { userId },
    )
    const reply = await chat(
      systemPrompt,
      [`日记标题：${title}\n日记正文：\n${diary}`],
      1200,
      0.8,
    )
    const parts = parseSegments(reply ?? '')
    return {
      title: truncate(parts.标题?.replace(/[「」“”"]/g, '').trim() || title, 60),
      summary: truncate(parts.摘要?.replace(/\s+/g, ' ').trim() || diaryPreview(diary, 150), 200),
      body: parts.正文?.trim() || diary,
    }
  } catch (error) {
    console.warn('[memory] 私念转公文失败，降级为原文:', (error as Error).message)
    return { title, summary: diaryPreview(diary, 150), body: diary }
  }
}

/**
 * 私念转公文：记忆 → 博客草稿（status=0）。
 * 幂等：同一记忆只维护一篇草稿（按 source_memory_id + status=0 查询，重复调用即更新）。
 */
export async function memoryToArticle(user: AuthUser, memoryId: number) {
  const note = await getOwnedNote(user, memoryId)
  if (note.status !== NOTE_STATUS.CONDENSED) {
    throw new AppError(400, '先凝聚成日记，再转为公开草稿')
  }
  if (!note.finalDiary?.trim()) {
    throw new AppError(400, '日记内容为空，无法转换')
  }
  if ((note.privacy ?? PRIVACY_PRIVATE) === PRIVACY_PUBLIC) {
    throw new AppError(400, '记忆已公开，无需再转草稿')
  }

  const draft = await generatePublicDraft(note, user.id)
  const content = cleanHtml(diaryToHtml(draft.body))
  const db = getDb()

  const existing = await findDraftBySourceMemory(memoryId)
  if (existing) {
    await db
      .update(blogArticle)
      .set({
        title: draft.title,
        content,
        summary: draft.summary,
        updateTime: new Date(),
      })
      .where(eq(blogArticle.id, existing.id))
    return { articleId: existing.id, title: draft.title, created: false }
  }

  try {
    const [inserted] = await db
      .insert(blogArticle)
      .values({
        authorId: note.userId,
        title: draft.title,
        content,
        summary: draft.summary,
        coverImage: note.coverPhoto || null,
        status: 0,
        views: 0,
        allowComment: 1,
        sourceMemoryId: note.id,
        sourceRev: note.updateTime ?? new Date(),
        manualEdited: 1,
        needsReview: 0,
      })
      .returning({ id: blogArticle.id })
    if (!inserted) throw new AppError(500, '草稿创建失败')
    return { articleId: inserted.id, title: draft.title, created: true }
  } catch (error) {
    // 并发重复插入命中唯一索引时，回查已存在的草稿
    if ((error as { code?: string }).code === '23505') {
      const again = await findDraftBySourceMemory(memoryId)
      if (again) return { articleId: again.id, title: draft.title, created: false }
    }
    throw error
  }
}

async function findDraftBySourceMemory(memoryId: number) {
  const db = getDb()
  const [row] = await db
    .select()
    .from(blogArticle)
    .where(
      and(
        eq(blogArticle.sourceMemoryId, memoryId),
        eq(blogArticle.status, 0),
        eq(blogArticle.isDeleted, 0),
      ),
    )
    .limit(1)
  return row
}

/** 当前登录用户是否为这篇文章的作者（用于「收进拾光」入口） */
export async function articleIsMine(user: AuthUser, articleId: number) {
  const db = getDb()
  const [row] = await db
    .select({ authorId: blogArticle.authorId, isDeleted: blogArticle.isDeleted })
    .from(blogArticle)
    .where(eq(blogArticle.id, articleId))
    .limit(1)
  if (!row || row.isDeleted === 1) return { mine: false }
  return { mine: row.authorId === user.id }
}

async function getOwnedArticle(user: AuthUser, articleId: number) {
  const db = getDb()
  const [row] = await db
    .select()
    .from(blogArticle)
    .where(and(eq(blogArticle.id, articleId), eq(blogArticle.isDeleted, 0)))
    .limit(1)
  if (!row) throw new AppError(404, '文章不存在')
  if (row.authorId !== user.id) {
    throw new AppError(403, '只能收录自己的文章')
  }
  if (row.status !== 1) throw new AppError(400, '只能收录已发布的文章')
  return row
}

/** AI 从公开文章提炼创作心境；失败时降级为原文截断 */
async function generateMoodFromArticle(article: ArticleRow, userId: number) {
  const plain = cleanToPlainText(article.content ?? '').slice(0, 4000)
  try {
    if (!(await isAgentSkillEnabled('shiguang.public_to_memory'))) {
      throw new Error('公文映私念已在后台停用')
    }
    const systemPrompt = await resolveSkillPrompt(
      'shiguang.public_to_memory',
      '你是「拾光」，用户专属的私人时光收纳者。用户刚写完一篇公开文章，请体会他写下这篇文字时的心境。' +
        '用第一人称、安静朴素的语气，写一段 150~300 字的私密记录，记录当时的情绪与状态；不升华、不说教、不引用全文。' +
        '严格按下面格式输出，不要输出别的解释：\n' +
        '【标题】不超过 20 字\n【情绪】2~3 个情绪词，用、分隔\n【正文】150~300 字',
      { userId },
    )
    const reply = await chat(
      systemPrompt,
      [`文章标题：${article.title}\n文章正文：\n${plain}`],
      800,
      0.8,
    )
    const parts = parseSegments(reply ?? '')
    return {
      title: truncate(parts.标题?.replace(/[「」“”"]/g, '').trim() || article.title, 60),
      emotions: parseEmotions(parts.情绪),
      body: parts.正文?.trim() || `今天重新读了一遍自己写下的《${article.title}》。`,
    }
  } catch (error) {
    console.warn('[memory] 公文映私念失败，降级为原文截断:', (error as Error).message)
    return {
      title: truncate(article.title, 60),
      emotions: [] as string[],
      body: `今天重新读了一遍自己写下的《${article.title}》。${diaryPreview(plain, 120)}`,
    }
  }
}

/**
 * 公文映私念：本人公开文章 → 私密记忆（kind=3，已成念）。
 * 幂等：同标题 + kind=3 + 10 分钟内已存在则直接复用。
 */
export async function articleToMemory(user: AuthUser, articleId: number) {
  const article = await getOwnedArticle(user, articleId)
  const db = getDb()

  const since = new Date(Date.now() - 10 * 60 * 1000)
  const [duplicate] = await db
    .select({ id: memoryNote.id })
    .from(memoryNote)
    .where(
      and(
        eq(memoryNote.userId, article.authorId),
        eq(memoryNote.kind, NOTE_KIND.MOOD),
        eq(memoryNote.autoTitle, truncate(article.title, 60)),
        eq(memoryNote.isDeleted, 0),
        gte(memoryNote.createTime, since),
      ),
    )
    .limit(1)
  if (duplicate) return { memoryId: duplicate.id, duplicated: true }

  const mood = await generateMoodFromArticle(article, user.id)
  const now = new Date()
  const [note] = await db
    .insert(memoryNote)
    .values({
      userId: user.id,
      kind: NOTE_KIND.MOOD,
      status: NOTE_STATUS.CONDENSED,
      privacy: PRIVACY_PRIVATE,
      autoTitle: mood.title,
      finalDiary: formatDiary(mood.body, mood.title),
      emotions: mood.emotions,
      finishTime: now,
      coverPhoto: '',
      coverThumb: '',
    })
    .returning()

  if (!note) throw new AppError(500, '记忆创建失败')

  try {
    await storeEmbedding(
      note.userId,
      note.id,
      note.autoTitle ?? '',
      `${note.autoTitle ?? ''}\n${note.finalDiary ?? ''}`,
      note.privacy ?? PRIVACY_PRIVATE,
      mood.emotions[0] ?? null,
    )
  } catch (error) {
    console.warn('[memory] 公文映私念写入向量失败:', (error as Error).message)
  }
  await ensureStat(user.id)

  return { memoryId: note.id, duplicated: false }
}
