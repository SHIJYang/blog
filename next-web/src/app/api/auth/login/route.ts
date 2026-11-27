import { and, eq } from 'drizzle-orm'
import bcrypt from 'bcryptjs'
import { z } from 'zod'
import { getDb } from '@/server/db/client'
import { sysUser } from '@/server/db/schema'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'
import { signToken } from '@/server/http/auth'

const loginSchema = z.object({
  username: z.string().trim().min(1, '用户名不能为空'),
  password: z.string().min(1, '密码不能为空'),
})

export async function POST(request: Request) {
  return handle(async () => {
    const body = await parseJsonBody(request, loginSchema)
    const db = getDb()

    const [user] = await db
      .select({
        id: sysUser.id,
        password: sysUser.password,
        role: sysUser.role,
        status: sysUser.status,
      })
      .from(sysUser)
      .where(and(eq(sysUser.username, body.username), eq(sysUser.isDeleted, 0)))
      .limit(1)

    if (!user || user.status !== 1 || !(await bcrypt.compare(body.password, user.password))) {
      throw new AppError(401, '用户名或密码错误')
    }

    const token = await signToken(body.username, user.role)
    return ok({ token, role: user.role })
  })
}
