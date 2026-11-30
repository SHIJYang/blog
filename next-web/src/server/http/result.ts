import { NextResponse } from 'next/server'

/**
 * 与 Spring Result 契约保持一致：
 * - HTTP 状态码恒为 200（除代理/基础设施错误）
 * - 业务结果看 body.code：200 成功，401 登录失效，403 无权限，400 参数错误，500 服务异常
 */
export function ok<T>(data: T = null as T, message = '操作成功', init?: ResponseInit) {
  return NextResponse.json({ code: 200, message, data }, init)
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
