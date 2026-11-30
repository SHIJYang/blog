import { randomBytes, randomInt } from 'node:crypto'
import { AppError } from '../../http/result'

/**
 * 图形验证码（内存存储，单机够用）。
 * 旧后端用 Java2D 生成 PNG；这里生成等价的 SVG（同样是 data URL），
 * 校验逻辑、一次性、5 分钟过期、用户 1 小时免验证窗口完全对齐。
 */
const EXPIRE_MS = 300_000
const VERIFY_WINDOW_MS = 3_600_000
const CHARS = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'

type CaptchaEntry = { code: string; expireAt: number }

const store = new Map<string, CaptchaEntry>()
const verifiedUsers = new Map<number, number>()

function generateCode() {
  let code = ''
  for (let i = 0; i < 4; i += 1) code += CHARS[randomInt(CHARS.length)]
  return code
}

function randomColor(min: number, max: number) {
  const span = max - min
  const r = min + randomInt(span)
  const g = min + randomInt(span)
  const b = min + randomInt(span)
  return `rgb(${r},${g},${b})`
}

function svgCaptcha(code: string) {
  const parts: string[] = [
    '<svg xmlns="http://www.w3.org/2000/svg" width="120" height="40" viewBox="0 0 120 40">',
    '<rect width="120" height="40" fill="#f5f7fa"/>',
  ]
  for (let i = 0; i < 6; i += 1) {
    parts.push(
      `<line x1="${randomInt(120)}" y1="${randomInt(40)}" x2="${randomInt(120)}" y2="${randomInt(40)}" stroke="${randomColor(0, 200)}" stroke-width="1"/>`,
    )
  }
  for (let i = 0; i < 40; i += 1) {
    parts.push(
      `<circle cx="${randomInt(120)}" cy="${randomInt(40)}" r="1" fill="${randomColor(0, 255)}"/>`,
    )
  }
  for (let i = 0; i < code.length; i += 1) {
    const x = 14 + i * 26
    const y = 28 + randomInt(5)
    const rotate = (Math.random() - 0.5) * 18
    parts.push(
      `<text x="${x}" y="${y}" font-family="Arial, sans-serif" font-size="26" font-weight="bold" fill="${randomColor(40, 160)}" transform="rotate(${rotate.toFixed(1)} ${x} ${y})">${code[i]}</text>`,
    )
  }
  parts.push('</svg>')
  return `data:image/svg+xml;base64,${Buffer.from(parts.join('')).toString('base64')}`
}

/** 生成验证码：{ key, image } */
export function generateCaptcha(): { key: string; image: string } {
  const key = randomBytes(16).toString('hex')
  const code = generateCode()
  store.set(key, { code, expireAt: Date.now() + EXPIRE_MS })
  return { key, image: svgCaptcha(code) }
}

/** 一次性校验（校验即删除） */
export function verifyCaptchaOnce(key: string | null | undefined, code: string | null | undefined) {
  if (!key || !code) {
    throw new AppError(400, '验证码不能为空')
  }
  const entry = store.get(key)
  if (!entry) {
    throw new AppError(400, '验证码已失效，请重新获取')
  }
  store.delete(key)
  if (entry.expireAt < Date.now()) {
    throw new AppError(400, '验证码已过期，请重新获取')
  }
  if (entry.code !== code.trim().toUpperCase()) {
    throw new AppError(400, '验证码错误')
  }
}

/** 带用户免验证窗口：1 小时内通过过一次则放行 */
export function verifyCaptchaForUser(
  userId: number,
  key: string | null | undefined,
  code: string | null | undefined,
) {
  const last = verifiedUsers.get(userId)
  if (last !== undefined && Date.now() - last < VERIFY_WINDOW_MS) return

  verifyCaptchaOnce(key, code)
  verifiedUsers.set(userId, Date.now())

  const now = Date.now()
  for (const [id, at] of verifiedUsers) {
    if (now - at >= VERIFY_WINDOW_MS) verifiedUsers.delete(id)
  }
}
