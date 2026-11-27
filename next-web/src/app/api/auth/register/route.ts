import bcrypt from 'bcryptjs'
import { and, eq, or } from 'drizzle-orm'
import { z } from 'zod'
import { getDb } from '@/server/db/client'
import { sysUser } from '@/server/db/schema'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'

const registerSchema = z.object({
  username: z.string().trim().min(4, '用户名长度需在 4-20 位之间').max(20, '用户名长度需在 4-20 位之间'),
  password: z.string().min(6, '密码长度需在 6-20 位之间').max(20, '密码长度需在 6-20 位之间'),
  nickname: z.string().trim().min(1, '昵称不能为空').max(50, '昵称过长'),
  email: z.string().trim().email('邮箱格式不正确'),
})

export async function POST(request: Request) {
  return handle(async () => {
    const body = await parseJsonBody(request, registerSchema)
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
