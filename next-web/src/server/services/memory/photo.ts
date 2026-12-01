import { randomBytes } from 'node:crypto'
import { mkdir, readFile, writeFile } from 'node:fs/promises'
import path from 'node:path'
import { eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { memoryPhoto, type MemoryNoteRow, type MemoryPhotoRow } from '../../db/schema'
import { AppError } from '../../http/result'

/**
 * 记忆照片受控存储（对应旧后端 MemoryPhotoService）。
 * 新照片落本地受控目录，DB 只存相对路径，对外统一走 /api/memory/photo/{id} 鉴权读取。
 * storage=2 是历史公网图，原样保留。
 */
const SUPPORTED_EXTENSIONS = new Set(['jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp', 'heic', 'heif'])
const MAX_BYTES = 10 * 1024 * 1024

export const STORAGE_CONTROLLED = 1
export const STORAGE_PUBLIC = 2

function uploadRoot() {
  return path.resolve(
    /*turbopackIgnore: true*/ process.env.MEMORY_UPLOAD_DIR ?? path.join(process.cwd(), 'uploads/memory'),
  )
}

/**
 * 兼容旧 Java 后端的照片目录。
 * 迁移前的受控照片落在 backend/uploads/memory（相对 Java 进程 cwd），
 * DB 里的相对路径与新目录一致，读取时按顺序回退即可恢复历史照片。
 * 可用 MEMORY_LEGACY_UPLOAD_DIRS 覆盖（多个目录用系统路径分隔符隔开）。
 */
function legacyUploadRoots(): string[] {
  const configured = process.env.MEMORY_LEGACY_UPLOAD_DIRS?.trim()
  if (configured) {
    return configured
      .split(path.delimiter)
      .map((dir) => dir.trim())
      .filter(Boolean)
      .map((dir) => path.resolve(/*turbopackIgnore: true*/ dir))
  }
  return [path.resolve(/*turbopackIgnore: true*/ process.cwd(), '..', 'backend', 'uploads', 'memory')]
}

/** 拼接并校验目标路径，禁止越出给定根目录。 */
function resolveInside(root: string, relative: string) {
  const target = path.resolve(/*turbopackIgnore: true*/ root, relative)
  if (!target.startsWith(root + path.sep)) throw new AppError(403, '非法照片路径')
  return target
}

function extensionOf(name: string) {
  const index = name.lastIndexOf('.')
  return index === -1 ? '' : name.slice(index + 1).toLowerCase()
}

function todayDir() {
  return new Date().toISOString().slice(0, 10)
}

export async function saveMemoryPhoto(
  file: File,
  userId: number,
  memoryId: number | null,
  sort = 0,
): Promise<MemoryPhotoRow> {
  if (!file || file.size === 0) throw new AppError(400, '请上传照片')

  const originalName = file.name || 'photo.jpg'
  const ext = extensionOf(originalName)
  if (!SUPPORTED_EXTENSIONS.has(ext)) {
    throw new AppError(400, '不支持的图片格式，支持 JPEG/PNG/WebP/HEIC 等')
  }
  if (file.size > MAX_BYTES) throw new AppError(400, '图片不能超过 10MB')

  const bytes = Buffer.from(await file.arrayBuffer())
  const day = todayDir()
  const dir = path.join(/*turbopackIgnore: true*/ uploadRoot(), day)
  const fileName = `${randomBytes(16).toString('hex')}.${ext}`

  try {
    await mkdir(dir, { recursive: true })
    await writeFile(path.join(/*turbopackIgnore: true*/ dir, fileName), bytes)
  } catch (error) {
    console.error('[memory] 照片存储失败:', (error as Error).message)
    throw new AppError(500, '照片保存失败')
  }

  const db = getDb()
  const [row] = await db
    .insert(memoryPhoto)
    .values({
      userId,
      memoryId,
      url: `${day}/${fileName}`,
      thumbUrl: `${day}/${fileName}`,
      storage: STORAGE_CONTROLLED,
      sort,
    })
    .returning()

  if (!row) throw new AppError(500, '照片保存失败')
  return row
}

/** 对外访问地址（不暴露磁盘路径） */
export function accessUrl(photo: MemoryPhotoRow | null | undefined) {
  return photo ? `/api/memory/photo/${photo.id}` : null
}

export function detectPhotoMime(bytes: Buffer) {
  if (bytes.length > 12 && bytes.subarray(0, 4).toString('ascii') === 'RIFF') return 'image/webp'
  if (bytes.length > 8 && bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) {
    return 'image/png'
  }
  if (bytes.length > 6 && bytes.subarray(0, 3).toString('ascii') === 'GIF') return 'image/gif'
  if (bytes.length > 2 && bytes[0] === 0xff && bytes[1] === 0xd8) return 'image/jpeg'
  if (bytes.length > 2 && bytes[0] === 0x42 && bytes[1] === 0x4d) return 'image/bmp'
  if (bytes.length > 12 && bytes.subarray(4, 8).toString('ascii') === 'ftyp') {
    const brand = bytes.subarray(8, 12).toString('ascii')
    if (/heic|heix|hevc|mif1|msf1/.test(brand)) return 'image/heic'
  }
  return 'application/octet-stream'
}

export async function readMemoryPhotoBytes(photo: MemoryPhotoRow | null | undefined): Promise<Buffer> {
  if (!photo?.url) throw new AppError(404, '照片不存在')
  if (photo.storage === STORAGE_PUBLIC) {
    throw new AppError(400, '该照片是历史公网图，无需经此接口读取')
  }

  // 新目录优先，再回退旧 Java 后端目录（迁移期历史照片）
  for (const root of [uploadRoot(), ...legacyUploadRoots()]) {
    const target = resolveInside(root, photo.url)
    try {
      return await readFile(target)
    } catch {
      // 该目录没有文件，继续尝试下一个
    }
  }
  throw new AppError(404, '照片文件不存在')
}

/** 供多模态 AI 使用：data URL（模型可直读，无需公网可访问） */
export async function memoryPhotoDataUrl(photo: MemoryPhotoRow | null | undefined): Promise<string> {
  const bytes = await readMemoryPhotoBytes(photo)
  return `data:${detectPhotoMime(bytes)};base64,${bytes.toString('base64')}`
}

export async function memoryPhotoMime(photo: MemoryPhotoRow): Promise<string> {
  return detectPhotoMime(await readMemoryPhotoBytes(photo))
}

/** 封面 URL → 可交给多模态模型读取的地址（受控照片转 data URL，公网图直接用） */
export async function coverImageForAi(note: MemoryNoteRow | null): Promise<string> {
  const cover = note?.coverPhoto?.trim()
  if (!cover) return ''
  if (/^https?:\/\//i.test(cover)) return cover

  const matched = cover.match(/^\/api\/memory\/photo\/(\d+)$/)
  if (!matched) return ''

  const db = getDb()
  const [photo] = await db
    .select()
    .from(memoryPhoto)
    .where(eq(memoryPhoto.id, Number(matched[1])))
    .limit(1)
  if (!photo) return ''

  try {
    return await memoryPhotoDataUrl(photo)
  } catch {
    return ''
  }
}
