/**
 * 轻量全局提示：只用于请求层错误反馈，不依赖 Element Plus，
 * 这样公开页面首屏不需要加载整套组件库。
 */
let container = null

function ensureContainer() {
  if (container && document.body.contains(container)) return container
  container = document.createElement('div')
  container.className = 'app-toast-stack'
  document.body.appendChild(container)
  return container
}

export function toast(message, type = 'info', duration = 3000) {
  if (!message || typeof document === 'undefined') return
  const el = document.createElement('div')
  el.className = `app-toast app-toast--${type}`
  el.setAttribute('role', type === 'error' ? 'alert' : 'status')
  el.textContent = String(message)
  ensureContainer().appendChild(el)
  requestAnimationFrame(() => el.classList.add('is-in'))
  window.setTimeout(() => {
    el.classList.remove('is-in')
    window.setTimeout(() => el.remove(), 260)
  }, duration)
}

export function toastError(message) {
  toast(message, 'error')
}
