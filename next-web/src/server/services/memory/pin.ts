import bcrypt from 'bcryptjs'
import { eq } from 'drizzle-orm'
import { randomBytes } from 'node:crypto'
import { getDb } from '../../db/client'
import { memoryAccessLog, sysUser, type MemoryNoteRow } from '../../db/schema'
import { AppError } from '../../http/result'
import { PRIVACY_PRIVATE, PRIVACY_PUBLIC, PRIVACY_SEALED } from './common'

/**
 * 封存解锁 + 记忆可见性统一收口（对应旧后端 MemoryPinService / MemoryVisibilityService）。
 *
 * 全局单一 PIN，解锁成功签发用户级短时令牌（5 分钟无操作失效，访问即续期）。
 * 令牌只放进程内存；改 PIN 后以 pin_updated_at 作为吊销水位。
 * 连续失败 5 次锁定 30 分钟。
 */
const MAX_FAILED = 5
const LOCK_MS = 30 * 60_000
const TOKEN_TTL_MS = 5 * 60_000

const TOKEN_HEADER = 'x-sealed-token'
const TOKEN_PARAM = 'sealedToken'

type TokenEntry = { userId: number; issuedAt: number; expiresAt: number }
const tokens = new Map<string, TokenEntry>()

export function getSealedToken(request: Request): string | null {
  const header = request.headers.get(TOKEN_HEADER)
  if (header && header.trim()) return header.trim()
  const param = new URL(request.url).searchParams.get(TOKEN_PARAM)
  return param && param.trim() ? param.trim() : null
}

export function revokeAll(userId: number) {
  for (const [token, entry] of tokens) {
    if (entry.userId === userId) tokens.delete(token)
  }
}

async function verifyToken(userId: number, token: string | null): Promise<boolean> {
  if (!token || !userId) return false
  const entry = tokens.get(token)
  if (!entry) return false

  const now = Date.now()
  if (entry.expiresAt < now || entry.userId !== userId) {
    tokens.delete(token)
    return false
  }

  const db = getDb()
  const [user] = await db
    .select({ pinUpdatedAt: sysUser.pinUpdatedAt })
    .from(sysUser)
    .where(eq(sysUser.id, userId))
    .limit(1)
  if (!user || (user.pinUpdatedAt && user.pinUpdatedAt.getTime() > entry.issuedAt)) {
    tokens.delete(token)
    return false
  }

  tokens.set(token, { userId, issuedAt: entry.issuedAt, expiresAt: now + TOKEN_TTL_MS })
  return true
}

/** 当前请求是否持有有效的封存解锁令牌 */
export async function isUnlocked(userId: number, request: Request): Promise<boolean> {
  return verifyToken(userId, getSealedToken(request))
}

/** 配合 <img> 场景：直接传 token（header 或 ?token=） */
export async function isUnlockedByToken(userId: number, token: string | null): Promise<boolean> {
  return verifyToken(userId, token)
}

async function requireUser(userId: number) {
  const db = getDb()
  const [user] = await db.select().from(sysUser).where(eq(sysUser.id, userId)).limit(1)
  if (!user) throw new AppError(404, '用户不存在')
  return user
}

/** 设置 / 重置 PIN（4~6 位数字），并吊销该用户所有已签发令牌 */
export async function setPin(userId: number, pin: string | null | undefined) {
  if (!pin || !/^\d{4,6}$/.test(pin)) {
    throw new AppError(400, 'PIN 需为 4~6 位数字')
  }
  const user = await requireUser(userId)
  const db = getDb()
  await db
    .update(sysUser)
    .set({
      privacyPinHash: await bcrypt.hash(pin, 10),
      pinFailedCount: 0,
      pinLockedUntil: null,
      pinUpdatedAt: new Date(),
      updateTime: new Date(),
    })
    .where(eq(sysUser.id, user.id))
  revokeAll(userId)
}

/** 校验 PIN，成功返回 5 分钟解锁令牌 */
export async function verifyPin(userId: number, pin: string | null | undefined) {
  const user = await requireUser(userId)
  if (!user.privacyPinHash) {
    throw new AppError(400, '尚未设置封存 PIN，请先设置')
  }

  const db = getDb()
  const now = new Date()
  if (user.pinLockedUntil && user.pinLockedUntil.getTime() > now.getTime()) {
    const minutes = Math.max(1, Math.ceil((user.pinLockedUntil.getTime() - now.getTime()) / 60_000))
    throw new AppError(423, `PIN 连续错误已锁定，请 ${minutes} 分钟后再试`)
  }

  const matched = pin ? await bcrypt.compare(pin, user.privacyPinHash) : false
  if (!matched) {
    const failed = (user.pinFailedCount ?? 0) + 1
    const locked = failed >= MAX_FAILED
    await db
      .update(sysUser)
      .set({
        pinFailedCount: locked ? 0 : failed,
        pinLockedUntil: locked ? new Date(now.getTime() + LOCK_MS) : null,
        updateTime: now,
      })
      .where(eq(sysUser.id, user.id))
    await audit(userId, null, PRIVACY_SEALED, 'unlock_fail')
    throw new AppError(403, locked ? 'PIN 连续错误 5 次，已锁定 30 分钟' : 'PIN 错误')
  }

  await db
    .update(sysUser)
    .set({ pinFailedCount: 0, pinLockedUntil: null, updateTime: now })
    .where(eq(sysUser.id, user.id))

  const token = randomBytes(16).toString('hex')
  tokens.set(token, { userId, issuedAt: now.getTime(), expiresAt: now.getTime() + TOKEN_TTL_MS })
  await audit(userId, null, PRIVACY_SEALED, 'unlock_success')
  return { token, expiresIn: TOKEN_TTL_MS / 1000 }
}

/** PIN 状态：是否已设置 / 是否锁定 / 当前请求是否已解锁 */
export async function pinStatus(userId: number, request: Request) {
  const user = await requireUser(userId)
  const now = Date.now()
  const locked = !!user.pinLockedUntil && user.pinLockedUntil.getTime() > now
  return {
    hasPin: !!user.privacyPinHash,
    locked,
    lockedUntil: locked && user.pinLockedUntil ? user.pinLockedUntil.toISOString() : '',
    unlocked: await isUnlocked(userId, request),
  }
}

function privacyOf(note: MemoryNoteRow) {
  return note.privacy ?? PRIVACY_PRIVATE
}

/** 单条记忆是否可读：本人；公开；或管理员在前端管理端显式请求 scope=all（封存仍除外） */
export async function canRead(
  note: MemoryNoteRow,
  currentUserId: number | null,
  request: Request,
  allowAll = false,
) {
  const privacy = privacyOf(note)
  const owner = currentUserId !== null && currentUserId === note.userId
  if (privacy === PRIVACY_SEALED) {
    return owner && (await isUnlocked(note.userId, request))
  }
  if (owner) return true
  if (allowAll && privacy !== PRIVACY_SEALED) return true
  return privacy === PRIVACY_PUBLIC
}

/** 校验可读，封存条目会记一条访问审计 */
export async function requireReadable(
  note: MemoryNoteRow,
  currentUserId: number | null,
  request: Request,
  allowAll = false,
) {
  if (!(await canRead(note, currentUserId, request, allowAll))) {
    if (privacyOf(note) === PRIVACY_SEALED && currentUserId === note.userId) {
      throw new AppError(403, '该记忆已封存，请先输入 PIN 解锁')
    }
    throw new AppError(403, '无权访问该记忆')
  }
  if (privacyOf(note) === PRIVACY_SEALED) {
    await audit(currentUserId, note.id, note.privacy, 'view_sealed', request)
  }
}

/** 封存记忆的内容操作（对话/凝聚/编辑）必须先解锁 */
export async function requireSealedAccess(note: MemoryNoteRow, request: Request) {
  if (privacyOf(note) === PRIVACY_SEALED && !(await isUnlocked(note.userId, request))) {
    throw new AppError(403, '该记忆已封存，请先输入 PIN 解锁')
  }
}

/** 写访问审计（失败不阻断主流程） */
export async function audit(
  userId: number | null,
  memoryId: number | null,
  privacy: number | null,
  action: string,
  request?: Request,
) {
  if (userId === null) return
  try {
    const db = getDb()
    const forwarded = request?.headers.get('x-forwarded-for')?.split(',')[0]?.trim()
    await db.insert(memoryAccessLog).values({
      userId,
      memoryId,
      privacy: privacy ?? PRIVACY_PRIVATE,
      action,
      ipAddress: (forwarded || request?.headers.get('x-real-ip') || '').slice(0, 50) || null,
      userAgent: request?.headers.get('user-agent')?.slice(0, 255) ?? null,
    })
  } catch (error) {
    console.warn('[memory] 写访问审计失败（不阻断）:', action, (error as Error).message)
  }
}
