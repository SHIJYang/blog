<template>
  <span class="uv-texthover">
    <span class="uv-texthover__base">{{ text }}</span>
    <span class="uv-texthover__hover" aria-hidden="true">{{ text }}</span>
  </span>
</template>

<script setup>
/**
 * Uiverse · Hover Text Fill（satyamchaudharydev / quick-chicken-50）
 * https://uiverse.io/satyamchaudharydev/quick-chicken-50 — MIT License
 * 纸金主题适配：悬停时暗金文字从左到右填充（无发光）。
 */
defineProps({ text: { type: String, required: true } })
</script>

<style scoped lang="scss">
.uv-texthover {
  position: relative;
  display: inline-block;
  white-space: nowrap;
  cursor: pointer;
  vertical-align: bottom;
}
.uv-texthover__base {
  color: inherit;
}
.uv-texthover__hover {
  position: absolute;
  inset: 0;
  width: 0%;
  overflow: hidden;
  white-space: nowrap;
  color: var(--accent-strong);
  transition: width 0.36s var(--ease-out);
  pointer-events: none;
}
.uv-texthover:hover .uv-texthover__hover,
.uv-texthover:focus-within .uv-texthover__hover {
  width: 100%;
}
@media (prefers-reduced-motion: reduce) {
  .uv-texthover__hover {
    transition: none;
  }
}
</style>
