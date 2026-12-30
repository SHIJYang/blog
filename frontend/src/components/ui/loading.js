/**
 * 全局自定义指令 v-loading：替代 Element Plus 的 loading 指令。
 * 用法与原页面保持一致：v-loading="loading"。
 */
export const loadingDirective = {
  mounted(el, binding) {
    el.__uiLoading = binding.value
    applyLoading(el, binding.value)
  },
  updated(el, binding) {
    if (el.__uiLoading === binding.value) return
    el.__uiLoading = binding.value
    applyLoading(el, binding.value)
  },
  unmounted(el) {
    removeLoading(el)
  }
}

function applyLoading(el, active) {
  if (active) {
    if (el.__uiLoadingEl) return
    el.classList.add('ui-loading-host')
    const mask = document.createElement('div')
    mask.className = 'ui-loading-mask'
    const ring = document.createElement('span')
    ring.className = 'ui-loading-ring'
    mask.appendChild(ring)
    el.appendChild(mask)
    el.__uiLoadingEl = mask
  } else {
    removeLoading(el)
  }
}

function removeLoading(el) {
  if (el.__uiLoadingEl) {
    el.__uiLoadingEl.remove()
    el.__uiLoadingEl = null
  }
  el.classList.remove('ui-loading-host')
}
