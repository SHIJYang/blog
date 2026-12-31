<template>
  <button
    class="dawn-btn"
    :class="[`dawn-btn--${variant}`, `dawn-btn--${size}`, { 'is-loading': loading }]"
    :type="type"
    :disabled="disabled || loading"
    @click="$emit('click', $event)"
  >
    <span v-if="loading" class="dawn-btn__spinner" aria-hidden="true"></span>
    <slot />
  </button>
</template>

<script setup>
/**
 * DawnUI · 主操作按钮本地化版本
 * Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
 * PolyForm Noncommercial License 1.0.0 — https://mcp.csuyincs.dpdns.org/LICENSE.md
 */
defineProps({
  variant: { type: String, default: 'primary' },
  size: { type: String, default: 'md' },
  type: { type: String, default: 'button' },
  loading: { type: Boolean, default: false },
  disabled: { type: Boolean, default: false }
})
defineEmits(['click'])
</script>

<style scoped lang="scss">
.dawn-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  height: 44px;
  padding: 0 16px;
  border: 1px solid transparent;
  border-radius: 10px;
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 500;
  line-height: 1;
  white-space: nowrap;
  cursor: pointer;
  transition: background-color 0.18s, border-color 0.18s, color 0.18s, opacity 0.18s;
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
  &:disabled {
    opacity: 0.46;
    cursor: not-allowed;
  }
  &--sm {
    height: 40px;
    padding: 0 12px;
    font-size: 14px;
  }
  &--lg {
    height: 48px;
    padding: 0 24px;
    font-size: 15px;
    font-weight: 600;
  }
  &--primary {
    background: var(--ui-primary-bg, #dfc070);
    border-color: var(--ui-primary-border, #bd953d);
    color: var(--ui-primary-text, #382805);
    font-weight: 600;
    &:hover:not(:disabled) {
      background: var(--ui-primary-hover, #d2af58);
    }
  }
  &--secondary {
    background: var(--bg-elevated);
    border-color: var(--border);
    color: var(--text-primary);
    &:hover:not(:disabled) {
      background: var(--surface);
      border-color: var(--accent-medium);
    }
  }
  &--ghost {
    background: transparent;
    border-color: var(--border);
    color: var(--text-secondary);
    &:hover:not(:disabled) {
      background: var(--surface);
      color: var(--text-primary);
    }
  }
  &--danger {
    background: rgba(180, 69, 47, 0.1);
    border-color: rgba(180, 69, 47, 0.3);
    color: var(--danger);
    &:hover:not(:disabled) {
      background: rgba(180, 69, 47, 0.16);
    }
  }
}
.dawn-btn__spinner {
  width: 14px;
  height: 14px;
  border-radius: 50%;
  border: 2px solid currentColor;
  border-right-color: transparent;
  animation: dawn-spin 0.8s linear infinite;
}
@keyframes dawn-spin {
  to {
    transform: rotate(360deg);
  }
}
</style>
