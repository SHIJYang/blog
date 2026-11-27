import { and, eq } from 'drizzle-orm'
import { getDb } from '../db/client'
import { blogConfig } from '../db/schema'
import { AppError } from '../http/result'

const SUPPORTED_EXTENSIONS = new Set(['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic', 'heif'])
const MAX_BYTES = 10 * 1024 * 1024
const PICUI_API_URL = process.env.PICUI_API_URL ?? 'https://picui.cn/api/v1'
const STRATEGY_ID = '8' // CDN-OS
const ALBUM_ID = '3353' // blog 相册

async function getPicuiToken() {
  const db = getDb()
  const [config] = await db
    .select({ value: blogConfig.configValue })
    .from(blogConfig)
    .where(and(eq(blogConfig.configKey, 'picui_token'), eq(blogConfig.isDeleted, 0)))
    .limit(1)

  const token = config?.value?.trim()
  if (!token) {
    throw new AppError(500, 'PicUI Token 未配置，请在系统配置中保存 picui_token')
  }
  return token
}

function extensionOf(name: string) {
  const index = name.lastIndexOf('.')
  return index === -1 ? '' : name.slice(index + 1).toLowerCase()
}

export async function uploadImageToPicui(file: File, isPrivate: boolean) {
  if (!file || file.size === 0) {
    throw new AppError(400, '请上传图片')
  }
  const originalName = file.name || 'photo.jpg'
  if (!SUPPORTED_EXTENSIONS.has(extensionOf(originalName))) {
    throw new AppError(400, '不支持的图片格式，支持 JPEG/PNG/WebP/GIF/BMP/HEIC/HEIF')
  }
  if (file.size > MAX_BYTES) {
    throw new AppError(400, '图片不能超过 10MB')
  }

  const token = await getPicuiToken()
  const body = new FormData()
  body.append('file', new Blob([await file.arrayBuffer()], { type: file.type || 'application/octet-stream' }), originalName)
  body.append('permission', isPrivate ? '0' : '1')
  body.append('strategy_id', STRATEGY_ID)
  body.append('album_id', ALBUM_ID)

  let response: Response
  try {
    response = await fetch(`${PICUI_API_URL}/upload`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' },
      body,
      signal: AbortSignal.timeout(30_000),
    })
  } catch (error) {
    console.error('[upload] picui request failed:', error)
    throw new AppError(500, '图床服务暂时不可用')
  }

  const payload = (await response.json().catch(() => null)) as
    | {
        status?: string | boolean
        message?: string
        data?: {
          links?: { url?: string; thumbnail_url?: string }
          url?: string
          public_url?: string
        }
      }
    | null

  if (!response.ok || !payload) {
    throw new AppError(500, '图床服务暂时不可用')
  }

  const success = payload.status === true || String(payload.status ?? '').toLowerCase() === 'success'
  if (!success) {
    throw new AppError(500, `PicUI 上传失败: ${payload.message ?? '上传失败'}`)
  }

  const links = payload.data?.links
  const url = links?.url || payload.data?.url || payload.data?.public_url
  if (!url) {
    throw new AppError(500, 'PicUI 上传成功但未返回图片地址')
  }

  return { url, thumbnail_url: links?.thumbnail_url || url }
}
