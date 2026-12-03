import { handle, ok } from '@/server/http/result'
import { requireUser, signToken } from '@/server/http/auth'

/**
 * 静默续期：用仍在有效期内的 token 换一张新的 7 天票。
 * <p>
 * 前端在启动时若发现上次续期超过 N 天就调一次，活跃用户不会在使用中途被踢下线。
 * 注意这里重新读取了库里的角色，所以被降权的账号续期后拿到的就是新角色。
 */
export async function POST(request: Request) {
  return handle(async () => {
    const user = await requireUser(request)
    const token = await signToken(user.username, user.role)
    return ok({ token, role: user.role }, '续期成功')
  })
}
