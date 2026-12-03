import { and, count, eq, ne } from 'drizzle-orm'
import bcrypt from 'bcryptjs'
import { getDb } from '../db/client'
import { sysUser } from '../db/schema'
import { AppError } from '../http/result'

/**
 * 用户系统公共规则。
 *
 * 密码策略、登录失败锁定、账号自我保护都收在这里，避免
 * 「注册/改密/管理员重置」三条路径各写一套导致口径不一致。
 */

/** 密码长度区间：与前端表单 maxlength、Flutter 端校验保持一致 */
export const PASSWORD_MIN = 8
export const PASSWORD_MAX = 20

/** 连续失败多少次锁定、锁多久 */
export const LOGIN_MAX_FAILURES = 5
export const LOGIN_LOCK_MINUTES = 15

/**
 * 密码强度校验：8-20 位，且必须同时包含字母和数字。
 * <p>
 * 只做「字母 + 数字」这一条，是因为它拦得住弱口令又不至于逼用户记符号；
 * 历史账号的短密码不追溯，只在下次设置新密码时生效。
 */
export function assertPasswordStrength(password: string, fieldName = '密码') {
  if (password.length < PASSWORD_MIN || password.length > PASSWORD_MAX) {
    throw new AppError(400, `${fieldName}长度需在 ${PASSWORD_MIN}-${PASSWORD_MAX} 位之间`)
  }
  if (!/[A-Za-z]/.test(password) || !/\d/.test(password)) {
    throw new AppError(400, `${fieldName}需同时包含字母和数字`)
  }
}

/** 取真实来源 IP：Nginx 反代后 request.ip 拿不到，优先读 X-Forwarded-For 首个地址 */
export function clientIp(request: Request): string | null {
  const forwarded = request.headers.get('x-forwarded-for')
  if (forwarded) {
    const first = forwarded.split(',')[0]?.trim()
    if (first) return first.slice(0, 64)
  }
  const real = request.headers.get('x-real-ip')?.trim()
  return real ? real.slice(0, 64) : null
}

// ==================== 登录失败锁定 ====================

/**
 * 记一次登录失败；达到阈值时写入锁定截止时间。
 * <p>
 * 计数按账号维度（不是 IP），这样换 IP 撞库也拦得住；代价是别人可以故意
 * 打满你的账号，所以锁定时长只给 15 分钟，且不做永久锁定。
 */
export async function recordLoginFailure(user: {
  id: number
  loginFailedCount: number
}): Promise<{ locked: boolean; remainAttempts: number }> {
  const db = getDb()
  const next = user.loginFailedCount + 1
  const shouldLock = next >= LOGIN_MAX_FAILURES
  const lockedUntil = shouldLock ? new Date(Date.now() + LOGIN_LOCK_MINUTES * 60 * 1000) : null

  await db
    .update(sysUser)
    .set({
      loginFailedCount: shouldLock ? 0 : next,
      loginLockedUntil: lockedUntil,
      updateTime: new Date(),
    })
    .where(eq(sysUser.id, user.id))

  return {
    locked: shouldLock,
    remainAttempts: shouldLock ? 0 : Math.max(0, LOGIN_MAX_FAILURES - next),
  }
}

/** 登录成功：清零失败计数、解除锁定，顺便记审计字段 */
export async function recordLoginSuccess(userId: number, ip: string | null) {
  const db = getDb()
  await db
    .update(sysUser)
    .set({
      loginFailedCount: 0,
      loginLockedUntil: null,
      lastLoginTime: new Date(),
      lastLoginIp: ip,
      updateTime: new Date(),
    })
    .where(eq(sysUser.id, userId))
}

/** 是否处于锁定中 */
export function isLocked(user: { loginLockedUntil: Date | null }): boolean {
  return !!user.loginLockedUntil && user.loginLockedUntil.getTime() > Date.now()
}

/** 锁定还剩多少分钟（向上取整，用于提示） */
export function lockRemainMinutes(user: { loginLockedUntil: Date | null }): number {
  if (!isLocked(user)) return 0
  return Math.ceil((user.loginLockedUntil!.getTime() - Date.now()) / 60000)
}

// ==================== 自助账户 ====================

export type Profile = {
  id: number
  username: string
  nickname: string
  email: string
  avatar: string | null
  role: string
  status: number
  createTime: Date | null
  lastLoginTime: Date | null
}

/** 当前登录用户资料（不含密码、PIN 等敏感字段） */
export async function getProfile(userId: number): Promise<Profile> {
  const db = getDb()
  const [row] = await db
    .select({
      id: sysUser.id,
      username: sysUser.username,
      nickname: sysUser.nickname,
      email: sysUser.email,
      avatar: sysUser.avatar,
      role: sysUser.role,
      status: sysUser.status,
      createTime: sysUser.createTime,
      lastLoginTime: sysUser.lastLoginTime,
    })
    .from(sysUser)
    .where(and(eq(sysUser.id, userId), eq(sysUser.isDeleted, 0)))
    .limit(1)

  if (!row) throw new AppError(404, '用户不存在')
  return row
}

export type ProfileInput = {
  nickname?: string | null
  email?: string | null
  avatar?: string | null
}

/**
 * 修改自己的资料。
 * <p>
 * 只开放昵称/邮箱/头像三样：用户名是登录凭据不能改，角色和状态属于管理员权限，
 * 这里刻意不接收，避免"给自己升管理员"这类越权。
 */
export async function updateProfile(userId: number, input: ProfileInput) {
  const db = getDb()
  const patch: Partial<typeof sysUser.$inferInsert> = { updateTime: new Date() }

  if (input.nickname != null && input.nickname.trim()) {
    patch.nickname = input.nickname.trim()
  }

  if (input.email != null && input.email.trim()) {
    const email = input.email.trim()
    const [conflict] = await db
      .select({ id: sysUser.id })
      .from(sysUser)
      .where(and(eq(sysUser.email, email), eq(sysUser.isDeleted, 0), ne(sysUser.id, userId)))
      .limit(1)
    if (conflict) throw new AppError(400, '该邮箱已被其他账号绑定')
    patch.email = email
  }

  // 头像允许清空（前端传空串表示移除）
  if (input.avatar !== undefined && input.avatar !== null) {
    patch.avatar = input.avatar.trim() || null
  }

  await db.update(sysUser).set(patch).where(eq(sysUser.id, userId))
}

/** 自助改密：先验原密码，再校验强度 */
export async function changePassword(userId: number, oldPassword: string, newPassword: string) {
  const db = getDb()
  const [user] = await db
    .select({ password: sysUser.password })
    .from(sysUser)
    .where(and(eq(sysUser.id, userId), eq(sysUser.isDeleted, 0)))
    .limit(1)

  if (!user) throw new AppError(404, '用户不存在')
  if (!(await bcrypt.compare(oldPassword, user.password))) {
    throw new AppError(400, '原密码不正确')
  }
  if (oldPassword === newPassword) {
    throw new AppError(400, '新密码不能与原密码相同')
  }
  assertPasswordStrength(newPassword, '新密码')

  await db
    .update(sysUser)
    .set({ password: await bcrypt.hash(newPassword, 10), updateTime: new Date() })
    .where(eq(sysUser.id, userId))
}

/** 管理员重置他人密码：不需要原密码，但仍走同一套强度校验 */
export async function resetPasswordByAdmin(userId: number, newPassword: string) {
  assertPasswordStrength(newPassword, '新密码')
  const db = getDb()
  const [user] = await db
    .select({ id: sysUser.id })
    .from(sysUser)
    .where(and(eq(sysUser.id, userId), eq(sysUser.isDeleted, 0)))
    .limit(1)
  if (!user) throw new AppError(404, '用户不存在')

  await db
    .update(sysUser)
    .set({
      password: await bcrypt.hash(newPassword, 10),
      // 重置密码顺便解锁，避免管理员改完还得干等锁定时间
      loginFailedCount: 0,
      loginLockedUntil: null,
      updateTime: new Date(),
    })
    .where(eq(sysUser.id, userId))
}

// ==================== 管理员侧保护 ====================

/** 系统里还剩几个可用管理员（未删除且启用） */
export async function countActiveAdmins(): Promise<number> {
  const db = getDb()
  const [row] = await db
    .select({ value: count() })
    .from(sysUser)
    .where(and(eq(sysUser.role, 'ADMIN'), eq(sysUser.isDeleted, 0), eq(sysUser.status, 1)))
  return Number(row?.value ?? 0)
}

/**
 * 禁止把系统改成"没有管理员"：删除、降级、禁用最后一个可用 ADMIN 都要拦住。
 * 否则后台会彻底进不去，只能改库救。
 */
export async function assertNotLastAdmin(targetUserId: number) {
  const db = getDb()
  const [target] = await db
    .select({ role: sysUser.role, status: sysUser.status })
    .from(sysUser)
    .where(and(eq(sysUser.id, targetUserId), eq(sysUser.isDeleted, 0)))
    .limit(1)

  if (!target) return
  if (target.role !== 'ADMIN' || target.status !== 1) return
  if ((await countActiveAdmins()) <= 1) {
    throw new AppError(400, '这是系统最后一个管理员，不能删除、禁用或降级')
  }
}
