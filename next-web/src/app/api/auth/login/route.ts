import { and, eq } from 'drizzle-orm'
import bcrypt from 'bcryptjs'
import { z } from 'zod'
import { getDb } from '@/server/db/client'
import { sysUser } from '@/server/db/schema'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'
import { signToken } from '@/server/http/auth'
import { peekLimit, resetLimit } from '@/server/http/rate-limit'
import {
  LOGIN_LOCK_MINUTES,
  LOGIN_MAX_FAILURES,
  clientIp,
  isLocked,
  lockRemainMinutes,
  recordLoginFailure,
  recordLoginSuccess,
} from '@/server/services/user'

const loginSchema = z.object({
  username: z.string().trim().min(1, '用户名不能为空'),
  password: z.string().min(1, '密码不能为空'),
})

/** 同一 IP 5 分钟内最多尝试 20 次：拦自动化撞库，正常手输远到不了 */
const IP_LIMIT = 20
const IP_WINDOW_MS = 5 * 60 * 1000

export async function POST(request: Request) {
  return handle(async () => {
    const body = await parseJsonBody(request, loginSchema)
    const db = getDb()
    const ip = clientIp(request)

    // 1) IP 维度限流：这里只看不计数，真正计数发生在失败分支
    if (ip) {
      const ipLimit = peekLimit(`login:${ip}`, IP_LIMIT, IP_WINDOW_MS)
      if (!ipLimit.ok) {
        throw new AppError(429, `登录尝试过于频繁，请 ${ipLimit.retryAfterSec} 秒后再试`)
      }
    }

    const [user] = await db
      .select({
        id: sysUser.id,
        username: sysUser.username,
        password: sysUser.password,
        role: sysUser.role,
        status: sysUser.status,
        loginFailedCount: sysUser.loginFailedCount,
        loginLockedUntil: sysUser.loginLockedUntil,
      })
      .from(sysUser)
      .where(and(eq(sysUser.username, body.username), eq(sysUser.isDeleted, 0)))
      .limit(1)

    // 2) 锁定中直接拒绝，不再跑 bcrypt（锁定期间也别给人当哈希靶子）
    if (user && isLocked(user)) {
      throw new AppError(
        401,
        `账号已锁定，请 ${lockRemainMinutes(user)} 分钟后重试，或联系管理员重置密码`,
      )
    }

    if (user && user.status !== 1) {
      throw new AppError(403, '账号已被禁用，请联系管理员')
    }

    const passwordOk = !!user && (await bcrypt.compare(body.password, user.password))

    if (!user || !passwordOk) {
      if (!user) {
        // 用户名不存在：不落计数，也不透露账号是否存在
        throw new AppError(401, '用户名或密码错误')
      }

      // 3) 失败计数按账号维度累计（换 IP 也拦得住），达阈值即锁定
      const result = await recordLoginFailure({
        id: user.id,
        loginFailedCount: user.loginFailedCount,
      })
      if (result.locked) {
        throw new AppError(
          401,
          `密码连续错误 ${LOGIN_MAX_FAILURES} 次，账号已锁定 ${LOGIN_LOCK_MINUTES} 分钟`,
        )
      }
      throw new AppError(
        401,
        result.remainAttempts > 0
          ? `用户名或密码错误，还可尝试 ${result.remainAttempts} 次`
          : '用户名或密码错误',
      )
    }

    // 4) 成功：清零计数、记录登录审计、签发 token
    await recordLoginSuccess(user.id, ip)
    if (ip) resetLimit(`login:${ip}`)

    const token = await signToken(user.username, user.role)
    return ok({ token, role: user.role })
  })
}
