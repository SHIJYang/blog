import { NextResponse } from 'next/server'

/**
 * 与 Spring Result 契约保持一致：
 * - HTTP 状态码恒为 200（除代理/基础设施错误）
 * - 业务结果看 body.code：200 成功，401 登录失效，403 无权限，400 参数错误，500 服务异常
 * - 时间统一序列化为 Asia/Shanghai 墙上时间、不带时区后缀（见 toContractTime）
 */

/** 数据库存 timestamptz，业务侧一律按北京时间展示，与 V1 的 timestamptz + Spring LocalDateTime 对齐 */
const SHANGHAI_OFFSET_MS = 8 * 60 * 60 * 1000

/**
 * Date → "2026-12-03T01:20:00"。
 * <p>
 * 为什么要自己转：{@code NextResponse.json} 走 {@code JSON.stringify}，{@code Date} 会被序列化成
 * 带 {@code Z} 的 UTC 串（"2026-12-02T17:20:00.000Z"）。而旧后端（Spring）返回的是
 * {@code LocalDateTime}，即"北京时间、无时区后缀"，前端多处直接用
 * {@code String(t).replace('T',' ').slice(0,19)} 展示。两种格式混用会让发布时间整整差 8 小时，
 * 所以这里统一成旧契约的格式，四端（Web / 拾光 / 发布器）都不用改解析逻辑。
 */
function toContractTime(date: Date): string {
  return new Date(date.getTime() + SHANGHAI_OFFSET_MS).toISOString().slice(0, 19)
}

/**
 * 递归把响应体里的 Date 换成契约时间串。
 * <p>
 * 只看 Date / 数组 / 普通对象，其它（string、number、null、Buffer 派生）原样返回；
 * 用 WeakSet 挡住循环引用，避免异常响应把序列化打死。
 */
function normalizeTime(value: unknown, seen: WeakSet<object> = new WeakSet()): unknown {
  if (value instanceof Date) {
    return Number.isNaN(value.getTime()) ? null : toContractTime(value)
  }
  if (Array.isArray(value)) {
    return value.map((item) => normalizeTime(item, seen))
  }
  if (value && typeof value === 'object') {
    // Uint8Array / Buffer 之类的二进制不要展开重建
    if (ArrayBuffer.isView(value)) return value
    if (seen.has(value)) return value
    seen.add(value)
    const out: Record<string, unknown> = {}
    for (const [key, item] of Object.entries(value)) {
      out[key] = normalizeTime(item, seen)
    }
    return out
  }
  return value
}

export function ok<T>(data: T = null as T, message = '操作成功', init?: ResponseInit) {
  return NextResponse.json({ code: 200, message, data: normalizeTime(data) }, init)
}

export function fail(code: number, message: string) {
  return NextResponse.json({ code, message, data: null })
}

export class AppError extends Error {
  constructor(
    public readonly code: number,
    message: string,
  ) {
    super(message)
    this.name = 'AppError'
  }
}

export async function handle(fn: () => Promise<Response>): Promise<Response> {
  try {
    return await fn()
  } catch (error) {
    if (error instanceof AppError) {
      return fail(error.code, error.message)
    }
    console.error('[api] unhandled error:', error)
    return fail(500, '服务器内部错误')
  }
}
