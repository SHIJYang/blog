let toastStack = null

function ensureToastStack() {
  if (toastStack && document.body.contains(toastStack)) return toastStack
  toastStack = document.createElement('div')
  toastStack.className = 'ui-toast-stack'
  document.body.appendChild(toastStack)
  return toastStack
}

function showToast(message, type = 'info', duration = 2600) {
  const stack = ensureToastStack()
  const el = document.createElement('div')
  el.className = `ui-toast ui-toast--${type}`
  el.textContent = String(message ?? '')
  stack.appendChild(el)
  requestAnimationFrame(() => el.classList.add('is-in'))
  setTimeout(() => {
    el.classList.remove('is-in')
    setTimeout(() => el.remove(), 220)
  }, duration)
}

export const UiMessage = {
  info: (message, duration) => showToast(message, 'info', duration),
  success: (message, duration) => showToast(message, 'success', duration),
  warning: (message, duration) => showToast(message, 'warning', duration),
  error: (message, duration) => showToast(message, 'error', duration)
}

export function UiMessageBox(options = {}) {
  const {
    title = '提示',
    message = '',
    confirmButtonText = '确定',
    cancelButtonText = '取消',
    type = 'warning',
    showCancelButton = true,
    beforeClose
  } = typeof options === 'string' ? { message: options } : options

  return new Promise((resolve, reject) => {
    const mask = document.createElement('div')
    mask.className = 'ui-confirm-mask'
    const box = document.createElement('div')
    box.className = 'ui-confirm'
    box.setAttribute('role', 'dialog')
    box.setAttribute('aria-modal', 'true')
    const titleEl = document.createElement('div')
    titleEl.className = 'ui-confirm__title'
    titleEl.textContent = title
    const body = document.createElement('div')
    body.className = 'ui-confirm__body'
    body.textContent = String(message ?? '')
    const foot = document.createElement('div')
    foot.className = 'ui-confirm__foot'
    const cancelBtn = document.createElement('button')
    cancelBtn.type = 'button'
    cancelBtn.className = 'ui-btn'
    cancelBtn.textContent = cancelButtonText
    const confirmBtn = document.createElement('button')
    confirmBtn.type = 'button'
    confirmBtn.className = `ui-btn ${type === 'danger' ? 'ui-btn--danger' : 'ui-btn--primary'}`
    confirmBtn.textContent = confirmButtonText
    if (showCancelButton) foot.appendChild(cancelBtn)
    foot.appendChild(confirmBtn)
    box.append(titleEl, body, foot)
    mask.appendChild(box)
    document.body.appendChild(mask)

    const cleanup = () => {
      mask.classList.remove('is-in')
      setTimeout(() => mask.remove(), 220)
      window.removeEventListener('keydown', onKeydown)
    }
    const close = (action) => {
      if (typeof beforeClose === 'function') {
        beforeClose(action, cleanup, () => {
          cleanup()
          action === 'confirm' ? resolve(action) : reject(action)
        })
        return
      }
      cleanup()
      if (action === 'confirm') resolve(action)
      else reject(action)
    }
    const onKeydown = (event) => {
      if (event.key === 'Escape') close('cancel')
      if (event.key === 'Enter') close('confirm')
    }
    cancelBtn.addEventListener('click', () => close('cancel'))
    confirmBtn.addEventListener('click', () => close('confirm'))
    mask.addEventListener('click', (event) => {
      if (event.target === mask) close('cancel')
    })
    window.addEventListener('keydown', onKeydown)
    requestAnimationFrame(() => {
      mask.classList.add('is-in')
      confirmBtn.focus()
    })
  })
}

UiMessageBox.confirm = (message, title = '提示', options = {}) =>
  UiMessageBox({
    ...(typeof options === 'object' ? options : {}),
    message,
    title,
    type: options?.type || 'warning'
  })
UiMessageBox.alert = (message, title = '提示', options = {}) =>
  UiMessageBox({
    ...(typeof options === 'object' ? options : {}),
    message,
    title,
    showCancelButton: false
  })
UiMessageBox.prompt = () => Promise.reject(new Error('prompt 未实现'))
