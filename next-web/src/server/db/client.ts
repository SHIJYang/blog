import { drizzle } from 'drizzle-orm/postgres-js'
import postgres from 'postgres'
import * as schema from './schema'

/**
 * Supabase / 远程 PG 连接。
 * - prepare: false：兼容 Supabase transaction pooler（6543）；会话池（5432）同样可用
 * - 连接池默认 5，避免多实例把 Supabase 连接数打满
 * - 非本地地址强制 SSL
 */
function createDb(url: string) {
  const isLocal = /(^|@)(localhost|127\.0\.0\.1)[:/]/.test(url)
  const sql = postgres(url, {
    prepare: false,
    max: Number(process.env.DB_POOL_MAX ?? 5),
    idle_timeout: 20,
    connect_timeout: 10,
    ssl: isLocal ? false : 'require',
  })
  return drizzle(sql, { schema })
}

type Db = ReturnType<typeof createDb>

const globalForDb = globalThis as unknown as { __blogDb?: Db }

export function getDb(): Db {
  if (globalForDb.__blogDb) return globalForDb.__blogDb

  const url = process.env.DATABASE_URL
  if (!url) {
    throw new Error('DATABASE_URL 未配置')
  }

  const db = createDb(url)
  // dev 热重载与生产单例都复用同一个连接池
  globalForDb.__blogDb = db
  return db
}

export { schema }
