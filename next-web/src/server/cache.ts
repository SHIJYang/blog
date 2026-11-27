/**
 * 进程内 TTL 缓存：公开读接口用它挡住远程 PG 的重复查询。
 * 多实例部署时每个实例各缓存一份，配合响应头 s-maxage 还能被 CDN/反代再缓存一层。
 */
type Entry = { expiresAt: number; value: unknown }

const MAX_ENTRIES = 300
const store = new Map<string, Entry>()

export async function cached<T>(key: string, ttlSeconds: number, load: () => Promise<T>): Promise<T> {
  const now = Date.now()
  const hit = store.get(key)
  if (hit && hit.expiresAt > now) {
    return hit.value as T
  }
  if (hit) store.delete(key)

  const value = await load()
  if (store.size >= MAX_ENTRIES) {
    const oldest = store.keys().next().value
    if (oldest !== undefined) store.delete(oldest)
  }
  store.set(key, { expiresAt: now + ttlSeconds * 1000, value })
  return value
}

export function clearCache(prefix?: string) {
  if (!prefix) {
    store.clear()
    return
  }
  for (const key of store.keys()) {
    if (key.startsWith(prefix)) store.delete(key)
  }
}

/** 公开读接口统一响应头：允许 CDN 缓存 30s，过期后 5 分钟内可先回旧的再后台刷新 */
export const PUBLIC_CACHE_HEADERS = {
  'Cache-Control': 'public, s-maxage=30, stale-while-revalidate=300',
}
