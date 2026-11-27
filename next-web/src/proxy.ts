import { NextResponse, type NextRequest } from 'next/server'

/**
 * Next.js 16 起 middleware 更名为 proxy。
 * 这里只做 CORS：未配置 CORS_ALLOW_ORIGINS 时回显请求 Origin（便于本地联调），
 * 生产环境务必显式配置允许的来源。
 */
const configuredOrigins = (process.env.CORS_ALLOW_ORIGINS ?? '')
  .split(',')
  .map((origin) => origin.trim())
  .filter(Boolean)

function corsHeaders(origin: string | null): Record<string, string> {
  const allowAll = configuredOrigins.length === 0
  const matched =
    allowAll || (origin !== null && (configuredOrigins.includes('*') || configuredOrigins.includes(origin)))
  const allowOrigin = matched ? (origin ?? '*') : ''

  const headers: Record<string, string> = {
    'Access-Control-Allow-Methods': 'GET,POST,PUT,PATCH,DELETE,OPTIONS',
    'Access-Control-Allow-Headers': 'Authorization,Content-Type,X-Sealed-Token',
    'Access-Control-Max-Age': '86400',
    Vary: 'Origin',
  }
  if (allowOrigin) headers['Access-Control-Allow-Origin'] = allowOrigin
  return headers
}

export function proxy(request: NextRequest) {
  if (!request.nextUrl.pathname.startsWith('/api/')) {
    return NextResponse.next()
  }

  const headers = corsHeaders(request.headers.get('origin'))

  if (request.method === 'OPTIONS') {
    return new NextResponse(null, { status: 204, headers })
  }

  const response = NextResponse.next()
  for (const [key, value] of Object.entries(headers)) {
    response.headers.set(key, value)
  }
  return response
}

export const config = {
  matcher: '/api/:path*',
}
