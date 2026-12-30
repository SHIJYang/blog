<template>
  <span class="dawn-loader" :class="`dawn-loader--${size}`" role="status" :aria-label="label">
    <i v-for="i in 4" :key="i" :style="{ animationDelay: `${(i - 1) * 0.12}s` }"></i>
  </span>
</template>

<script setup>
/**
 * DawnUI · Newton Dots loader 本地化移植
 * Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
 * PolyForm Noncommercial License 1.0.0 — https://mcp.csuyincs.dpdns.org/LICENSE.md
 */
defineProps({
  size: { type: String, default: 'md' },
  label: { type: String, default: '加载中' }
})
</script>

<style scoped lang="scss">
.dawn-loader {
  display: inline-flex;
  align-items: flex-end;
  gap: 4px;
  height: 18px;
  vertical-align: -4px;
  i {
    display: block;
    width: 5px;
    height: 5px;
    border-radius: 50%;
    background: var(--accent);
    animation: dawn-newton 1.1s cubic-bezier(0.34, 1.56, 0.64, 1) infinite;
  }
  &--sm i {
    width: 4px;
    height: 4px;
  }
  &--lg i {
    width: 7px;
    height: 7px;
  }
}
@keyframes dawn-newton {
  0%,
  100% {
    transform: translateY(0) scale(1);
    opacity: 0.45;
  }
  35% {
    transform: translateY(-9px) scale(1.08);
    opacity: 1;
  }
  60% {
    transform: translateY(0) scale(0.94);
    opacity: 0.75;
  }
}
@media (prefers-reduced-motion: reduce) {
  .dawn-loader i {
    animation: none;
    opacity: 0.8;
  }
}
</style>
