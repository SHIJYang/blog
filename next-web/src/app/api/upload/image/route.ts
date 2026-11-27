import { handle, ok, AppError } from '@/server/http/result'
import { uploadImageToPicui } from '@/server/services/upload'

export async function POST(request: Request) {
  return handle(async () => {
    const url = new URL(request.url)

    let form: FormData
    try {
      form = await request.formData()
    } catch {
      throw new AppError(400, '请上传图片')
    }

    const file = form.get('file')
    if (!(file instanceof File)) {
      throw new AppError(400, '请上传图片')
    }

    const rawPrivate = form.get('isPrivate') ?? url.searchParams.get('isPrivate') ?? '0'
    const isPrivate = String(rawPrivate) === '1'

    const data = await uploadImageToPicui(file, isPrivate)
    return ok(data, '操作成功', { headers: { 'Cache-Control': 'no-store' } })
  })
}
