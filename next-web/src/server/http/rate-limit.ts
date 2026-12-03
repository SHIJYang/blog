/**
 * 进程内滑动窗口限流。
 *
 * 用途：注册、登录这类"没有验证码、又必须防刷"的入口。单实例（pm2 fork 模式）够用；
 * 一旦以后多实例部署，需要换成 Redis 或数据库计数，这里留了 TODO。
 *
 * 实现刻意简单：Map<key, 时间戳数组>，每次调用顺手裁掉窗口外的记录，
 * key 数量超过上限时整体清理一遍过期项，避免被随机 key 撑爆内存。
 */

type Hits = number[]

const store = new Map<string, Hits>()
const MAX_KEYS = 5000

function pruneExpired(windowMs: number, now: number) {
  for (const [key, hits] of store) {
    const alive = hits.filter((t) => now - t < windowMs)
    if (alive.length) store.set(key, alive)
    else store.delete(key)
  }
}

export type LimitResult = {
  ok: boolean
  /** 本次还剩多少次机会（ok=false 时为 0） */
  remain: number
  /** 建议的重试等待秒数 */
  retryAfterSec: number
}

/**
 * 记一次命中并判断是否超限。
 *
 * @param key     限流维度，如 `register:1.2.3.4`
 * @param limit   窗口内允许次数
 * @param windowMs 窗口长度（毫秒）
 */
export function hitLimit(key: string, limit: number, windowMs: number): LimitResult {
  const now = Date.now()
  if (store.size > MAX_KEYS) pruneExpired(windowMs, now)

  const hits = (store.get(key) ?? []).filter((t) => now - t < windowMs)

  if (hits.length >= limit) {
    store.set(key, hits)
    const oldest = hits[0] ?? now
    return { ok: false, remain: 0, retryAfterSec: Math.max(1, Math.ceil((windowMs - (now - oldest)) / 1000)) }
  }

  hits.push(now)
  store.set(key, hits)
  return { ok: true, remain: limit - hits.length, retryAfterSec: 0 }
}

/** 只读判断，不计数（用于登录前置检查，避免"看一眼就扣次数"） */
export function peekLimit(key: string, limit: number, windowMs: number): LimitResult {
  const now = Date.now()
  const hits = (store.get(key) ?? []).filter((t) => now - t < windowMs)
  if (hits.length >= limit) {
    const oldest = hits[0] ?? now
    return { ok: false, remain: 0, retryAfterSec: Math.max(1, Math.ceil((windowMs - (now - oldest)) / 1000)) }
  }
  return { ok: true, remain: limit - hits.length, retryAfterSec: 0 }
}

/** 成功后清空该维度计数（登录成功、注册成功后调用） */
export function resetLimit(key: string) {
  store.delete(key)
}
