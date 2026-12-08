/**
 * 拾光 / 念生域公共常量与格式化工具。
 * 常量与旧后端实体保持一致，数据库结构不做任何改动。
 */

export const PRIVACY_PUBLIC = 0
export const PRIVACY_PRIVATE = 1
export const PRIVACY_SEALED = 2

export const NOTE_STATUS = {
  NOT_STARTED: 1,
  CHATTING: 2,
  CONDENSED: 3,
  ABANDONED: 4,
} as const

export const NOTE_KIND = {
  PHOTO: 1,
  FRAGMENT: 2,
  MOOD: 3,
} as const

export const MSG_TYPE = {
  USER_TEXT: 1,
  AI_TEXT: 2,
  USER_IMAGE: 3,
} as const

export const INSIGHT_SOURCE = {
  AI: 1,
  USER: 2,
} as const

/** 日记正文摘要：去掉 markdown 记号与换行，超出后截断并加省略号 */
export function diaryPreview(diary: string | null | undefined, maxLen = 80): string {
  if (!diary) return ''
  const plain = diary
    .replace(/#+\s*/g, '')
    .replace(/\*\*/g, '')
    .replace(/[\r\n]+/g, ' ')
    .trim()
  return plain.length <= maxLen ? plain : `${plain.slice(0, maxLen)}…`
}

/** 与旧后端 DiaryFormatter.format 一致：日期抬头 + 「标题」 + 正文 */
export function formatDiary(aiText: string | null | undefined, title: string | null | undefined): string {
  const date = new Intl.DateTimeFormat('zh-CN', {
    timeZone: 'Asia/Shanghai',
    year: 'numeric',
    month: 'long',
    day: 'numeric',
  }).format(new Date())

  let out = `${date}\n\n`
  if (title && title.trim()) out += `「${title.trim()}」\n\n`
  out += (aiText ?? '').trim()
  return out
}

export function truncate(value: string | null | undefined, max: number): string {
  if (!value) return ''
  return value.length <= max ? value : value.slice(0, max)
}

/** 数组（text[]）→ 逗号串，供 VO 输出 */
export function joinEmotions(values: string[] | null | undefined): string {
  return (values ?? []).join(',')
}

/** 逗号串 → 去空数组 */
export function splitEmotions(value: string | null | undefined): string[] {
  if (!value) return []
  return value
    .split(',')
    .map((item) => item.trim())
    .filter(Boolean)
}

/**
 * 查询范围：默认永远只查自己（App 内管理员也一样）。
 * 只有管理员在前端管理端显式传 allowAll（scope=all）时才允许跨用户；
 * 传 targetUserId 也必须在 allowAll 之下才生效。
 */
export function resolveScope(
  isAdmin: boolean,
  currentUserId: number,
  targetUserId?: number | null,
  allowAll = false,
): number | null {
  if (!isAdmin || !allowAll) return currentUserId
  return targetUserId ?? null
}
