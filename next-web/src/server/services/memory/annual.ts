import { and, eq, ne, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { blogArticle, idea, memoryMessage, memoryNote } from '../../db/schema'
import type { AuthUser } from '../../http/auth'
import { NOTE_STATUS, PRIVACY_SEALED, joinEmotions } from './common'

/**
 * 年度报告（公私双轴）：
 * - 私：记忆数、对话条数、按月分布、Top 情绪、最活跃月、代表记忆 3 条；
 * - 公：公开文章数、阅读量；
 * - 念生：六态分布。
 * 封存与废弃记忆不参与任何统计。
 */
export async function annualReport(user: AuthUser, year: number) {
  const db = getDb()
  const yearOf = (time: unknown) =>
    sql`extract(year from ${time} at time zone 'Asia/Shanghai') = ${year}`

  const noteConditions = and(
    eq(memoryNote.userId, user.id),
    eq(memoryNote.isDeleted, 0),
    ne(memoryNote.privacy, PRIVACY_SEALED),
    ne(memoryNote.status, NOTE_STATUS.ABANDONED),
    yearOf(sql`coalesce(${memoryNote.finishTime}, ${memoryNote.createTime})`),
  )

  const [monthly, notes, messageRows, articleRow, ideaRows] = await Promise.all([
    db
      .select({
        month: sql<number>`extract(month from coalesce(${memoryNote.finishTime}, ${memoryNote.createTime}) at time zone 'Asia/Shanghai')::int`,
        count: sql<number>`count(*)::int`,
      })
      .from(memoryNote)
      .where(noteConditions)
      .groupBy(
        sql`extract(month from coalesce(${memoryNote.finishTime}, ${memoryNote.createTime}) at time zone 'Asia/Shanghai')`,
      ),
    db
      .select({
        id: memoryNote.id,
        title: memoryNote.autoTitle,
        emotions: memoryNote.emotions,
        diary: memoryNote.finalDiary,
        time: sql<Date | null>`coalesce(${memoryNote.finishTime}, ${memoryNote.createTime})`,
      })
      .from(memoryNote)
      .where(noteConditions),
    db
      .select({
        memoryId: memoryMessage.memoryId,
        count: sql<number>`count(*)::int`,
      })
      .from(memoryMessage)
      .innerJoin(memoryNote, eq(memoryMessage.memoryId, memoryNote.id))
      .where(
        and(
          eq(memoryMessage.userId, user.id),
          eq(memoryMessage.isDeleted, 0),
          eq(memoryNote.isDeleted, 0),
          ne(memoryNote.privacy, PRIVACY_SEALED),
          yearOf(memoryMessage.createTime),
        ),
      )
      .groupBy(memoryMessage.memoryId),
    db
      .select({
        count: sql<number>`count(*)::int`,
        views: sql<number>`coalesce(sum(${blogArticle.views}), 0)::int`,
      })
      .from(blogArticle)
      .where(
        and(
          eq(blogArticle.authorId, user.id),
          eq(blogArticle.status, 1),
          eq(blogArticle.isDeleted, 0),
          yearOf(blogArticle.createTime),
        ),
      ),
    db
      .select({ state: idea.state, count: sql<number>`count(*)::int` })
      .from(idea)
      .where(and(eq(idea.userId, user.id), eq(idea.isDeleted, 0), yearOf(idea.createTime)))
      .groupBy(idea.state),
  ])

  const monthMap = new Map(monthly.map((row) => [Number(row.month), Number(row.count)]))
  const months = Array.from({ length: 12 }, (_, index) => ({
    month: index + 1,
    count: monthMap.get(index + 1) ?? 0,
  }))
  const peak = months.reduce((best, item) => (item.count > best.count ? item : best), months[0])

  const emotionCounter = new Map<string, number>()
  for (const note of notes) {
    for (const tag of note.emotions ?? []) {
      const value = tag.trim()
      if (value) emotionCounter.set(value, (emotionCounter.get(value) ?? 0) + 1)
    }
  }
  const topEmotions = [...emotionCounter.entries()]
    .sort((a, b) => b[1] - a[1])
    .slice(0, 5)
    .map(([emotion, count]) => ({ emotion, count }))

  const messageCountMap = new Map(messageRows.map((row) => [row.memoryId, Number(row.count)]))
  const highlights = notes
    .map((note) => {
      const messages = messageCountMap.get(note.id) ?? 0
      const emotions = (note.emotions ?? []).filter(Boolean).length
      const diaryLength = (note.diary ?? '').trim().length
      return { note, score: messages * 2 + emotions + diaryLength / 100 }
    })
    .sort((a, b) => b.score - a.score)
    .slice(0, 3)
    .map(({ note }) => ({
      id: note.id,
      title: note.title,
      emotions: joinEmotions(note.emotions),
      time: note.time,
    }))

  return {
    year,
    memory: {
      total: notes.length,
      messageCount: messageRows.reduce((sum, row) => sum + Number(row.count), 0),
      months,
      topEmotions,
      peakMonth: peak?.count ? peak.month : null,
      highlights,
    },
    public: {
      articleCount: Number(articleRow[0]?.count ?? 0),
      views: Number(articleRow[0]?.views ?? 0),
    },
    idea: {
      distribution: ideaRows.map((row) => ({ state: row.state, count: Number(row.count) })),
    },
  }
}
