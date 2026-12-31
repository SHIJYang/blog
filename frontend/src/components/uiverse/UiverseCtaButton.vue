<template>
  <button
    :type="nativeType"
    class="uv-cta"
    :class="{ 'is-loading': loading }"
    :disabled="disabled || loading"
    :aria-label="ariaLabel || undefined"
    :aria-busy="loading || undefined"
    @click="$emit('click', $event)"
  >
    <span v-if="loading" class="uv-cta__spinner" aria-hidden="true"></span>
    <span class="uv-cta__label"><slot>{{ label }}</slot></span>
  </button>
</template>

<script setup>
/**
 * Uiverse · CTA Button（alexmaracinaru / empty-moose-12）
 * https://uiverse.io/alexmaracinaru/empty-moose-12 — MIT License
 * 纸金规范：统一为主按钮 —— 浅金填充、圆角 10、高 48、字重 600。
 */
defineProps({
  label: { type: String, default: '按钮' },
  nativeType: { type: String, default: 'button' },
  loading: { type: Boolean, default: false },
  disabled: { type: Boolean, default: false },
  ariaLabel: { type: String, default: '' }
})
defineEmits(['click'])
</script>

<style scoped lang="scss">
.uv-cta {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  height: 48px;
  padding: 0 24px;
  border: 1px solid var(--ui-primary-border, #bd953d);
  border-radius: 10px;
  background: var(--ui-primary-bg, #dfc070);
  color: var(--ui-primary-text, #382805);
  font-family: var(--font-ui);
  font-size: 15px;
  font-weight: 600;
  line-height: 1;
  white-space: nowrap;
  cursor: pointer;
  transition: background-color 0.18s, opacity 0.18s;
  &:hover:not(:disabled) {
    background: var(--ui-primary-hover, #d2af58);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
  &:disabled {
    opacity: 0.46;
    cursor: not-allowed;
  }
}
.uv-cta__label {
  white-space: nowrap;
}
.uv-cta__spinner {
  width: 16px;
  height: 16px;
  border: 2px solid currentColor;
  border-right-color: transparent;
  border-radius: 50%;
  animation: uv-cta-spin 0.8s linear infinite;
}
.is-loading {
  cursor: progress;
}
@keyframes uv-cta-spin {
  to {
    transform: rotate(360deg);
  }
}
@media (prefers-reduced-motion: reduce) {
  .uv-cta__spinner {
    animation: none;
  }
}
</style>
