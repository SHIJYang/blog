/**
 * 平台识别与 Release 资产匹配：用于「下载最新版」自动挑选适合当前系统的安装包。
 * 识别失败或没有匹配资产时回退为通用逻辑（由调用方处理）。
 */

const OS_LABELS = {
  windows: 'Windows',
  macos: 'macOS',
  linux: 'Linux',
  android: 'Android',
  ios: 'iOS'
}

export function osLabelFor(os) {
  return OS_LABELS[os] || ''
}

export function detectPlatform() {
  const ua = typeof navigator !== 'undefined' ? String(navigator.userAgent || '') : ''
  const platform = typeof navigator !== 'undefined' ? String(navigator.platform || '') : ''
  const uaData = typeof navigator !== 'undefined' ? navigator.userAgentData : null
  const uaPlatform = String(uaData?.platform || platform || '').toLowerCase()

  let os = 'unknown'
  if (/android/i.test(ua)) os = 'android'
  else if (/iphone|ipad|ipod/i.test(ua)) os = 'ios'
  else if (/windows|win32|win64/i.test(ua) || uaPlatform.includes('windows')) os = 'windows'
  else if (/macintosh|mac os x/i.test(ua) || uaPlatform.includes('mac')) os = 'macos'
  else if (
    /linux|x11|cros/i.test(ua) ||
    uaPlatform.includes('linux') ||
    uaPlatform.includes('chrome os') ||
    uaPlatform.includes('chromeos')
  ) {
    os = 'linux'
  }

  let arch = 'unknown'
  if (/arm64|aarch64|armv8|arm64-v8a/i.test(ua)) arch = 'arm64'
  else if (/x86_64|win64|x64|amd64|wow64/i.test(ua)) arch = 'x64'
  else if (os !== 'macos' && /armv7|armhf|arm32|armeabi/i.test(ua)) arch = 'arm'
  else if (/i[3-6]86|x86\b/i.test(ua) && !/x86_64/i.test(ua)) arch = 'x86'

  return { os, arch }
}

/** 尝试通过 userAgentData 高熵信息获取真实架构（如 Apple Silicon / Windows ARM） */
export async function detectPlatformDetailed() {
  const base = detectPlatform()
  try {
    const uaData = typeof navigator !== 'undefined' ? navigator.userAgentData : null
    if (uaData && typeof uaData.getHighEntropyValues === 'function') {
      const hints = await uaData.getHighEntropyValues(['architecture', 'bitness', 'platform'])
      const p = String(hints.platform || '').toLowerCase()
      let os = base.os
      if (p.includes('windows')) os = 'windows'
      else if (p.includes('mac')) os = 'macos'
      else if (p.includes('android')) os = 'android'
      else if (p.includes('ios')) os = 'ios'
      else if (p.includes('linux') || p.includes('chrome os') || p.includes('chromeos')) os = 'linux'

      let arch = base.arch
      const a = String(hints.architecture || '').toLowerCase()
      const bits = String(hints.bitness || '')
      if (a === 'arm') arch = bits === '32' || bits === '16' ? 'arm' : 'arm64'
      else if (a === 'x86') arch = bits === '64' ? 'x64' : bits === '32' ? 'x86' : arch

      return { os, arch }
    }
  } catch {
    // 忽略高熵信息获取失败，使用基础 UA 识别结果
  }
  return base
}

const JUNK_PATTERN =
  /(sha(?:1|2|224|256|384|512)|checksums?|sums?|md5|sbom|\.sig$|\.asc$|\.minisig$|\.blockmap$|\.txt$|\.ya?ml$)/i

export function isJunkAsset(name) {
  return JUNK_PATTERN.test(String(name || ''))
}

function assetArch(name) {
  const n = String(name || '').toLowerCase()
  if (/universal|all[-_ ]?platforms|any[-_ ]?platform/.test(n)) return 'universal'
  if (/arm64|aarch64|armv8|apple[-_ ]?silicon/.test(n)) return 'arm64'
  if (/armv7|armhf|arm32|armeabi|(?:^|[^a-z])arm(?:[^a-z0-9]|$)/.test(n)) return 'arm'
  if (/x86_64|x86-64|amd64|x64|win64|64[-_ ]?bit|64bit/.test(n)) return 'x64'
  if (/(?:^|[^a-z0-9])(?:x86|i[3-6]86|i686|win32|32[-_ ]?bit|32bit)(?:[^a-z0-9]|$)/.test(n)) {
    return 'x86'
  }
  return 'unknown'
}

function osScore(name, os) {
  const n = String(name || '').toLowerCase()
  if (os === 'windows') {
    let score = 0
    if (/\.(exe|msi|msix|msixbundle|appx)$/.test(n)) score += 60
    if (/(?:^|[^a-z])(win|win32|win64|windows)(?:[^a-z]|$)/.test(n)) score += 45
    if (/windows[-_ ]?(x64|x86|arm64|installer|setup)/.test(n)) score += 10
    if (/portable/.test(n)) score += 3
    if (/(macos|darwin|osx|linux|android|ios|\.dmg|\.pkg|\.apk|\.deb|\.rpm|appimage)/.test(n)) score -= 80
    return score
  }
  if (os === 'macos') {
    let score = 0
    if (/\.dmg$/.test(n)) score += 60
    if (/\.pkg$/.test(n)) score += 50
    if (/(?:^|[^a-z])(macos|mac|osx|darwin)(?:[^a-z]|$)/.test(n) || /[_-](macos|mac|osx|darwin)(\.|_|-|$)/.test(n)) {
      score += 45
    }
    if (/mac.*\.(zip|tar\.gz)$/.test(n)) score += 25
    if (/(windows|win32|win64|linux|android|ios|\.exe|\.msi|\.apk|\.deb|\.rpm|appimage)/.test(n)) score -= 80
    return score
  }
  if (os === 'linux') {
    let score = 0
    if (/\.appimage$/.test(n)) score += 60
    if (/\.deb$/.test(n)) score += 50
    if (/\.rpm$/.test(n)) score += 45
    if (/(?:^|[^a-z])(linux|ubuntu|debian|fedora|manjaro)(?:[^a-z]|$)/.test(n) || /[_-](linux|ubuntu|debian)(\.|_|-|$)/.test(n)) {
      score += 45
    }
    if (/linux.*\.(tar\.gz|tar\.xz|zip)$/.test(n)) score += 15
    if (/(windows|win32|win64|macos|darwin|osx|android|ios|\.exe|\.msi|\.dmg|\.pkg|\.apk)/.test(n)) score -= 80
    return score
  }
  if (os === 'android') {
    let score = 0
    if (/\.apk$/.test(n)) score += 70
    if (/\.aab$/.test(n)) score += 40
    if (/(?:^|[^a-z])android(?:[^a-z]|$)/.test(n)) score += 45
    if (/(windows|macos|darwin|osx|linux|ios|\.exe|\.dmg|\.deb|\.rpm|appimage)/.test(n)) score -= 80
    return score
  }
  if (os === 'ios') {
    let score = 0
    if (/\.ipa$/.test(n)) score += 70
    if (/(?:^|[^a-z])ios(?:[^a-z]|$)/.test(n)) score += 45
    if (/(windows|macos|darwin|osx|linux|android|\.exe|\.dmg|\.deb|\.rpm|appimage)/.test(n)) score -= 80
    return score
  }
  return 0
}

function archScore(assetArchValue, platformArch) {
  if (assetArchValue === 'universal') return 30
  if (!platformArch || platformArch === 'unknown' || assetArchValue === 'unknown') return 0
  if (assetArchValue === platformArch) return 25
  // x64 系统可运行 x86 程序，但优先级低于原生 x64
  if (platformArch === 'x64' && assetArchValue === 'x86') return 5
  return -60
}

/**
 * 从 Release 资产中挑出最适合当前平台（系统 + 架构）的下载包。
 * 没有可靠匹配时返回 null，由调用方回退到通用默认项。
 */
export function pickAssetForPlatform(assets, platform) {
  if (!Array.isArray(assets) || !platform || !platform.os || platform.os === 'unknown') return null
  const scored = []
  for (const asset of assets) {
    const name = String(asset?.name || '')
    if (!name || isJunkAsset(name)) continue
    const osPart = osScore(name, platform.os)
    if (osPart <= 0) continue
    const archPart = archScore(assetArch(name), platform.arch)
    scored.push({ asset, score: osPart + archPart })
  }
  if (!scored.length) return null
  scored.sort((a, b) => b.score - a.score)
  const best = scored[0]
  if (best.score <= 0) return null
  return best.asset
}
