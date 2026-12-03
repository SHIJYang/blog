/**
 * 时间展示统一出口。
 *
 * 后端契约：时间按北京时间（Asia/Shanghai）下发，不带时区后缀，例如 "2026-12-03T01:20:00"。
 * 但历史上也出现过带 Z 的 UTC 串（"2026-12-02T17:20:00.000Z"），直接 slice 就会差 8 小时。
 * 所以这里先统一解析成绝对时刻，再固定按北京时间格式化，两种写法都能显示正确。
 */

const SHANGHAI_OFFSET_MS = 8 * 60 * 60 * 1000

const pad = (n) => String(n).padStart(2, '0')

/**
 * 后端时间 → Date。
 * 没有时区后缀的一律按 +08:00 解释（浏览器对无时区串的解析规则不统一，不能依赖）。
 */
export function toDate(value) {
  if (!value) return null
  if (value instanceof Date) return Number.isNaN(value.getTime()) ? null : value

  let s = String(value).trim()
  if (!s) return null
  // "2026-12-03 01:20:00"（部分接口/旧数据用空格分隔）
  if (/^\d{4}-\d{2}-\d{2} \d{2}/.test(s)) s = s.replace(' ', 'T')
  // 只有日期时间、没有 Z / ±HH:mm 的，补上北京时间偏移
  if (s.includes('T') && !/(?:Z|[+-]\d{2}:?\d{2})$/.test(s)) s += '+08:00'

  const d = new Date(s)
  return Number.isNaN(d.getTime()) ? null : d
}

/** 取北京时间的年月日时分秒（用 UTC getter 读偏移后的绝对毫秒，规避本机时区） */
function shanghaiParts(date) {
  const t = new Date(date.getTime() + SHANGHAI_OFFSET_MS)
  return {
    y: t.getUTCFullYear(),
    m: t.getUTCMonth() + 1,
    d: t.getUTCDate(),
    h: t.getUTCHours(),
    mi: t.getUTCMinutes(),
    s: t.getUTCSeconds()
  }
}

/** 2026-12-03 */
export function formatDate(value) {
  const d = toDate(value)
  if (!d) return ''
  const p = shanghaiParts(d)
  return `${p.y}-${pad(p.m)}-${pad(p.d)}`
}

/** 2026-12-03 01:20:00 */
export function formatDateTime(value) {
  const d = toDate(value)
  if (!d) return ''
  const p = shanghaiParts(d)
  return `${p.y}-${pad(p.m)}-${pad(p.d)} ${pad(p.h)}:${pad(p.mi)}:${pad(p.s)}`
}

/** 2026-12-03 01:20 */
export function formatDateTimeShort(value) {
  const d = toDate(value)
  if (!d) return ''
  const p = shanghaiParts(d)
  return `${p.y}-${pad(p.m)}-${pad(p.d)} ${pad(p.h)}:${pad(p.mi)}`
}
