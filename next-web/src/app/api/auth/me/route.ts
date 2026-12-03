import { connection } from 'next/server'
import { handle, ok } from '@/server/http/result'
import { requireUser } from '@/server/http/auth'
import { getProfile } from '@/server/services/user'

/**
 * 当前登录用户资料。
 * 前端登录后拉一次缓存到 store，用于顶部头像/昵称、个人中心表单回填。
 */
export async function GET(request: Request) {
  await connection()

  return handle(async () => {
    const user = await requireUser(request)
    return ok(await getProfile(user.id))
  })
}
