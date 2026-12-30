/**
 * 轻量全局提示兼容层：统一委托给 UiMessage（自定义 UI 组件系统），
 * 让请求层和公开组件与后台页共享同一套 toast 视觉。
 */
import { UiMessage } from '@/components/ui/feedback'

export function toast(message, type = 'info', duration) {
  if (!message) return
  const show = UiMessage[type] || UiMessage.info
  show(message, duration)
}

export function toastError(message) {
  UiMessage.error(message)
}
