import { AppError } from '../../http/result'

/**
 * AI 接口内存限流：单用户每分钟窗口计数（对应旧后端 AiRateLimitAspect）。
 * 单机部署够用；多实例时每个实例独立计数。
 */
const WINDOW_MS = 60_000
const counters = new Map<string, number>()

function limitPerMinute() {
  const raw = Number(process.env.MEMORY_AI_RATE_LIMIT ?? 10)
  return Number.isFinite(raw) && raw > 0 ? raw : 10
}

export function assertAiRateLimit(userId: number) {
  const bucket = Math.floor(Date.now() / WINDOW_MS)
  const key = `ai:${userId}:${bucket}`
  const count = (counters.get(key) ?? 0) + 1
  counters.set(key, count)

  if (counters.size > 10_000) {
    for (const existing of counters.keys()) {
      const bucketPart = existing.slice(existing.lastIndexOf(':') + 1)
      if (Number(bucketPart) < bucket - 2) counters.delete(existing)
    }
  }

  if (count > limitPerMinute()) {
    throw new AppError(429, '操作太频繁，请稍后再试')
  }
}
