import { asc, eq } from 'drizzle-orm'
import { getDb } from '@/server/db/client'
import { blogConfig, blogLink } from '@/server/db/schema'
import { and } from 'drizzle-orm'

export async function listPublicLinks() {
  const db = getDb()
  return db
    .select()
    .from(blogLink)
    .where(and(eq(blogLink.status, 1), eq(blogLink.isDeleted, 0)))
    .orderBy(asc(blogLink.sort))
}

export async function getPublicConfigMap() {
  const db = getDb()
  const rows = await db
    .select({ key: blogConfig.configKey, value: blogConfig.configValue })
    .from(blogConfig)
    .where(and(eq(blogConfig.isPublic, 1), eq(blogConfig.isDeleted, 0)))

  const result: Record<string, string | null> = {}
  for (const row of rows) {
    result[row.key] = row.value
  }
  return result
}
