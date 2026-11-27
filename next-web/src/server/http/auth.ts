import { SignJWT, jwtVerify } from 'jose'
import { and, eq } from 'drizzle-orm'
import { getDb } from '../db/client'
import { sysUser } from '../db/schema'
import { AppError } from './result'

export type AuthUser = {
  id: number
  username: string
  nickname: string
  email: string
  avatar: string | null
  role: string
}

function getSecret() {
  const secret = process.env.JWT_SECRET
  if (!secret) {
    throw new Error('JWT_SECRET 未配置')
  }
  return new TextEncoder().encode(secret)
}

/** 与旧后端一致的 claims：sub=username，role 字段，7 天过期 */
export async function signToken(username: string, role: string) {
  return new SignJWT({ role })
    .setProtectedHeader({ alg: 'HS256' })
    .setSubject(username)
    .setIssuedAt()
    .setExpirationTime('7d')
    .sign(getSecret())
}

function readBearer(request: Request) {
  const header = request.headers.get('authorization') ?? ''
  if (!header.startsWith('Bearer ')) return null
  const token = header.slice(7).trim()
  return token || null
}

/** 解析 JWT 并回库确认用户仍启用；失败返回 null */
export async function getAuthUser(request: Request): Promise<AuthUser | null> {
  const token = readBearer(request)
  if (!token) return null
  return getUserFromToken(token)
}

/** 用裸 token 换用户（供 <img> 场景的 ?token= 使用） */
export async function getUserFromToken(token: string): Promise<AuthUser | null> {
  if (!token) return null
  try {
    const { payload } = await jwtVerify(token, getSecret())
    const username = payload.sub
    if (!username) return null

    const db = getDb()
    const [user] = await db
      .select({
        id: sysUser.id,
        username: sysUser.username,
        nickname: sysUser.nickname,
        email: sysUser.email,
        avatar: sysUser.avatar,
        role: sysUser.role,
      })
      .from(sysUser)
      .where(and(eq(sysUser.username, username), eq(sysUser.isDeleted, 0), eq(sysUser.status, 1)))
      .limit(1)

    return user ?? null
  } catch {
    return null
  }
}

export async function requireUser(request: Request): Promise<AuthUser> {
  const user = await getAuthUser(request)
  if (!user) {
    throw new AppError(401, '登录已失效，请重新登录')
  }
  return user
}

export async function requireRoles(request: Request, roles: string[]): Promise<AuthUser> {
  const user = await requireUser(request)
  if (!roles.includes(user.role)) {
    throw new AppError(403, '无权访问该资源')
  }
  return user
}
