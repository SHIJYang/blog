import { connection } from 'next/server'
import { z } from 'zod'
import { handle, ok, AppError } from '@/server/http/result'
import { parseJsonBody, parsePage } from '@/server/http/pagination'
import { requireRoles } from '@/server/http/auth'
import { createUser, deleteUser, getUserById, pageUsers, updateUser } from '@/server/services/admin'

const userSchema = z.object({
  id: z.number().int().positive().nullable().optional(),
  username: z.string().trim().min(1).max(50).nullable().optional(),
  // 编辑表单会把密码框留空提交，空串等价"不修改"，所以这里不能用 min(1)
  password: z.string().max(100).nullable().optional(),
  nickname: z.string().trim().min(1).max(50).nullable().optional(),
  email: z.string().trim().max(100).nullable().optional(),
  avatar: z.string().max(255).nullable().optional(),
  role: z.enum(['ADMIN', 'AUTHOR', 'READER']).nullable().optional(),
  status: z.number().int().min(0).max(1).nullable().optional(),
})

type RouteContext = { params: Promise<{ segments?: string[] }> }

export async function GET(request: Request, { params }: RouteContext) {
  await connection()

  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const { segments } = await params
    const segment = segments?.[0]

    if (!segment || segment === 'page') {
      const url = new URL(request.url)
      const data = await pageUsers(parsePage(url), url.searchParams.get('keyword') ?? undefined)
      return ok(data)
    }

    const id = Number(segment)
    if (!Number.isInteger(id)) throw new AppError(400, '用户 ID 不合法')
    const user = await getUserById(id)
    if (!user) throw new AppError(404, '用户不存在')
    return ok(user)
  })
}

export async function POST(request: Request) {
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const body = await parseJsonBody(request, userSchema)
    await createUser(body)
    return ok('用户创建成功')
  })
}

export async function PUT(request: Request) {
  return handle(async () => {
    const operator = await requireRoles(request, ['ADMIN'])
    const body = await parseJsonBody(request, userSchema)
    await updateUser(body, operator.id)
    return ok(null, '用户信息更新成功')
  })
}

export async function DELETE(request: Request, { params }: RouteContext) {
  return handle(async () => {
    const operator = await requireRoles(request, ['ADMIN'])
    const { segments } = await params
    const id = Number(segments?.[0])
    if (!Number.isInteger(id)) throw new AppError(400, '用户 ID 不合法')
    await deleteUser(id, operator.id)
    return ok(null, '用户删除成功')
  })
}
