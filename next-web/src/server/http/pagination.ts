import { z } from 'zod'
import { AppError } from './result'

export type PageQuery = {
  current: number
  size: number
  offset: number
}

export function parsePage(url: URL, defaultSize = 10): PageQuery {
  const current = Math.max(1, Number(url.searchParams.get('current') ?? 1) || 1)
  const rawSize = Number(url.searchParams.get('size') ?? defaultSize) || defaultSize
  const size = Math.min(100, Math.max(1, rawSize))
  return { current, size, offset: (current - 1) * size }
}

/** 复刻 MyBatis-Plus Page 前端会用到的字段 */
export function pageResult<T>(records: T[], total: number, query: PageQuery) {
  return {
    records,
    total,
    size: query.size,
    current: query.current,
    pages: Math.ceil(total / query.size),
  }
}

export async function parseJsonBody<S extends z.ZodTypeAny>(
  request: Request,
  schema: S,
): Promise<z.infer<S>> {
  let raw: unknown
  try {
    raw = await request.json()
  } catch {
    throw new AppError(400, '请求体不是合法 JSON')
  }
  const parsed = schema.safeParse(raw)
  if (!parsed.success) {
    throw new AppError(400, parsed.error.issues[0]?.message ?? '参数校验失败')
  }
  return parsed.data
}
