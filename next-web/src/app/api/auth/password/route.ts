import { z } from 'zod'
import { handle, ok } from '@/server/http/result'
import { parseJsonBody } from '@/server/http/pagination'
import { requireUser } from '@/server/http/auth'
import { changePassword } from '@/server/services/user'

const passwordSchema = z.object({
  oldPassword: z.string().min(1, '请输入原密码'),
  newPassword: z.string().min(1, '请输入新密码').max(64, '新密码过长'),
})

/**
 * 自助修改密码：必须带原密码，防止 token 泄露后被直接改密踢人。
 * 改成功后旧 token 仍然有效（JWT 无状态），前端提示用户"下次登录用新密码"即可；
 * 若要强制所有端下线，需要引入 token 版本号，暂不做。
 */
export async function PUT(request: Request) {
  return handle(async () => {
    const user = await requireUser(request)
    const body = await parseJsonBody(request, passwordSchema)
    await changePassword(user.id, body.oldPassword, body.newPassword)
    return ok(null, '密码修改成功')
  })
}
