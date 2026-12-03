import bcrypt from 'bcryptjs'
import { and, eq, or } from 'drizzle-orm'
import { z } from 'zod'
import { getDb } from '@/server/db/client'
import { sysUser } from '@/server/db/schema'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'
import { hitLimit } from '@/server/http/rate-limit'
import { PASSWORD_MAX, PASSWORD_MIN, assertPasswordStrength, clientIp } from '@/server/services/user'

const registerSchema = z.object({
  username: z.string().trim().min(4, '用户名长度需在 4-20 位之间').max(20, '用户名长度需在 4-20 位之间'),
  // 长度先由 schema 兜底，字母+数字的组合要求在 service 里统一校验（与改密/重置同一套口径）
  password: z
    .string()
    .min(PASSWORD_MIN, `密码长度需在 ${PASSWORD_MIN}-${PASSWORD_MAX} 位之间`)
    .max(PASSWORD_MAX, `密码长度需在 ${PASSWORD_MIN}-${PASSWORD_MAX} 位之间`),
  nickname: z.string().trim().min(1, '昵称不能为空').max(50, '昵称过长'),
  email: z.string().trim().email('邮箱格式不正确'),
})

/** 同一 IP 每小时最多注册 3 个账号：验证码已全端移除，这里兜住批量注册 */
const REG_LIMIT = 3
const REG_WINDOW_MS = 60 * 60 * 1000

export async function POST(request: Request) {
  return handle(async () => {
    const body = await parseJsonBody(request, registerSchema)
    assertPasswordStrength(body.password)

    const ip = clientIp(request)
    if (ip) {
      const limit = hitLimit(`register:${ip}`, REG_LIMIT, REG_WINDOW_MS)
      if (!limit.ok) {
        throw new AppError(
          429,
          `注册过于频繁，请 ${Math.ceil(limit.retryAfterSec / 60)} 分钟后再试`,
        )
      }
    }

    const db = getDb()

    const [conflict] = await db
      .select({ username: sysUser.username, email: sysUser.email })
      .from(sysUser)
      .where(
        and(
          eq(sysUser.isDeleted, 0),
          or(eq(sysUser.username, body.username), eq(sysUser.email, body.email)),
        ),
      )
      .limit(1)

    if (conflict) {
      throw new AppError(
        400,
        conflict.username === body.username ? '该用户名已被注册' : '该邮箱已被绑定',
      )
    }

    const passwordHash = await bcrypt.hash(body.password, 10)
    await db.insert(sysUser).values({
      username: body.username,
      password: passwordHash,
      nickname: body.nickname,
      email: body.email,
      role: 'READER',
      status: 1,
    })

    return ok('注册成功')
  })
}
