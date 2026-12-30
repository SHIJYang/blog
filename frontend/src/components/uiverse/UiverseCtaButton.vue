<!--
From Uiverse.io by alexmaracinaru - https://uiverse.io/alexmaracinaru/empty-moose-12
MIT License, Copyright (c) alexmaracinaru (Alex Maracinaru)
-->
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
    <span class="uv-cta__label"><slot>{{ label }}</slot></span>
  </button>
</template>

<script setup>
/**
 * Uiverse · CTA Hover Underline Button（alexmaracinaru / empty-moose-12）
 * https://uiverse.io/alexmaracinaru/empty-moose-12 — MIT License
 * 保留文字 + 悬停下划线展开动效；按需求移除文字右侧箭头，类名使用 uv-cta 前缀隔离。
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
  flex: none;
  width: fit-content;
  padding: 0;
  border: none;
  background: none;
  color: #000;
  font-family: var(--font-ui);
  cursor: pointer;

  &:disabled {
    opacity: 0.45;
    cursor: not-allowed;
  }

  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 3px;
    border-radius: 4px;
  }

  &:hover:not(:disabled) .uv-cta__label::after,
  &:focus-visible .uv-cta__label::after {
    transform: scaleX(1);
    transform-origin: bottom left;
  }
}

.uv-cta__label {
  position: relative;
  padding-bottom: 7px;
  color: #000;
  font-size: 14px;
  letter-spacing: 4px;
  text-transform: uppercase;
  white-space: nowrap;

  &::after {
    content: '';
    position: absolute;
    left: 0;
    bottom: 0;
    width: 100%;
    height: 2px;
    background-color: #000;
    transform: scaleX(0);
    transform-origin: bottom right;
    transition: transform 0.25s ease-out;
  }
}

.is-loading {
  cursor: progress;
}

@media (prefers-reduced-motion: reduce) {
  .uv-cta__label::after {
    transition-duration: 0.01ms;
  }
}
</style>
