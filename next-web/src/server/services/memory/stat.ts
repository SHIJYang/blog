import { and, eq, inArray, ne, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { memoryNote, memoryUserStat } from '../../db/schema'
import { NOTE_STATUS, PRIVACY_SEALED } from './common'

/**
 * 用户记忆统计（对应旧后端 MemoryStatService）。
 * 维护「和念念的第 X 天 / 已记 X 段」。
 */
export async function ensureStat(userId: number) {
  const db = getDb()
  const [row] = await db
    .select({ value: sql<number>`count(*)::int` })
    .from(memoryUserStat)
    .where(eq(memoryUserStat.userId, userId))
  if (Number(row?.value ?? 0) > 0) return

  await db.insert(memoryUserStat).values({ userId, continueDays: 0, totalMemory: 0 })
}

export async function onMemoryCondensed(userId: number) {
  const db = getDb()
  const [stat] = await db
    .select()
    .from(memoryUserStat)
    .where(eq(memoryUserStat.userId, userId))
    .limit(1)

  if (!stat) {
    await db.insert(memoryUserStat).values({
      userId,
      continueDays: 1,
      totalMemory: 1,
      lastRecordTime: new Date(),
    })
    return
  }

  const today = startOfDay(new Date())
  const lastDate = stat.lastRecordTime ? startOfDay(stat.lastRecordTime) : null
  let continueDays = stat.continueDays ?? 1

  if (lastDate) {
    const gap = Math.round((today.getTime() - lastDate.getTime()) / 86_400_000)
    if (gap === 1) continueDays += 1
    else if (gap > 1) continueDays = 1
  }

  await db
    .update(memoryUserStat)
    .set({
      continueDays,
      totalMemory: (stat.totalMemory ?? 0) + 1,
      lastRecordTime: new Date(),
    })
    .where(eq(memoryUserStat.id, stat.id))
}

/** 进行中的记忆数（未开始/对话中，且非封存） */
export async function countChatting(userId?: number) {
  const db = getDb()
  const conditions = [
    inArray(memoryNote.status, [NOTE_STATUS.NOT_STARTED, NOTE_STATUS.CHATTING]),
    ne(memoryNote.privacy, PRIVACY_SEALED),
    eq(memoryNote.isDeleted, 0),
  ]
  if (userId !== undefined) conditions.push(eq(memoryNote.userId, userId))

  const [row] = await db
    .select({ value: sql<number>`count(*)::int` })
    .from(memoryNote)
    .where(and(...conditions))
  return Number(row?.value ?? 0)
}

function startOfDay(date: Date) {
  return new Date(date.getFullYear(), date.getMonth(), date.getDate())
}
