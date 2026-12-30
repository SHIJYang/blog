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
 * DawnUI · Follow Button / pill button 本地化移植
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
  gap: 7px;
  height: 38px;
  padding: 0 18px;
  border: 0;
  border-radius: 999px;
  font-family: var(--font-ui, 'Inter', system-ui, sans-serif);
  font-size: 14px;
  font-weight: 600;
  line-height: 1;
  white-space: nowrap;
  cursor: pointer;
  transition: background 0.3s, color 0.3s, box-shadow 0.3s, transform 0.28s cubic-bezier(0.34, 1.56, 0.64, 1), opacity 0.2s;
  &:active:not(:disabled) {
    transform: scale(0.96);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
  &:disabled {
    opacity: 0.35;
    cursor: default;
  }
  &--sm {
    height: 30px;
    padding: 0 13px;
    font-size: 12px;
  }
  &--lg {
    height: 44px;
    padding: 0 22px;
    font-size: 15px;
  }
  &--primary {
    background: var(--ui-primary-bg, #dfc070);
    color: var(--ui-primary-text, #382805);
    box-shadow: var(--ui-primary-shadow, 0 2px 8px rgba(126, 89, 9, 0.16));
    &:hover:not(:disabled) {
      background: var(--ui-primary-hover, #d2af58);
      box-shadow: var(--ui-primary-shadow-hover, 0 6px 18px rgba(126, 89, 9, 0.22));
    }
  }
  &--secondary {
    background: var(--bg-elevated);
    color: var(--text-primary);
    box-shadow: inset 0 0 0 1px var(--border);
    &:hover:not(:disabled) {
      background: var(--surface);
      box-shadow: inset 0 0 0 1px var(--accent-medium);
    }
  }
  &--ghost {
    background: transparent;
    color: var(--text-secondary);
    box-shadow: inset 0 0 0 1px var(--border);
    &:hover:not(:disabled) {
      background: var(--surface);
      color: var(--text-primary);
    }
  }
  &--danger {
    background: rgba(180, 69, 47, 0.08);
    color: var(--danger);
    box-shadow: inset 0 0 0 1px rgba(180, 69, 47, 0.25);
    &:hover:not(:disabled) {
      background: rgba(180, 69, 47, 0.14);
    }
  }
}
.dawn-btn__spinner {
  width: 13px;
  height: 13px;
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
