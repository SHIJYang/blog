import { z } from 'zod'
import { handle, ok } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'
import { requireUser } from '@/server/http/auth'
import { getProfile, updateProfile } from '@/server/services/user'

const profileSchema = z.object({
  nickname: z.string().trim().min(1, '昵称不能为空').max(50, '昵称过长').nullable().optional(),
  email: z.string().trim().email('邮箱格式不正确').max(100, '邮箱过长').nullable().optional(),
  // 空串表示移除头像
  avatar: z.string().max(255, '头像地址过长').nullable().optional(),
})

/**
 * 修改自己的资料（昵称 / 邮箱 / 头像）。
 * 用户名、角色、状态不在可改范围：攻击者拿到 token 也不能给自己提权。
 */
export async function PUT(request: Request) {
  return handle(async () => {
    const user = await requireUser(request)
    const body = await parseJsonBody(request, profileSchema)
    await updateProfile(user.id, body)
    return ok(await getProfile(user.id), '资料已更新')
  })
}
