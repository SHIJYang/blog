<template>
  <span class="uv-bounce" role="status" :aria-label="label">
    <i class="uv-bounce__dot"></i>
    <i class="uv-bounce__dot"></i>
    <i class="uv-bounce__dot"></i>
    <i class="uv-bounce__shadow"></i>
    <i class="uv-bounce__shadow"></i>
    <i class="uv-bounce__shadow"></i>
  </span>
</template>

<script setup>
/**
 * Uiverse · Bouncing Balls Loader（mobinkakei / grumpy-turtle-41）
 * https://uiverse.io/mobinkakei/grumpy-turtle-41 — MIT License
 * 配色适配纸金奶油主题。
 */
defineProps({ label: { type: String, default: '加载中' } })
</script>

<style scoped lang="scss">
.uv-bounce {
  position: relative;
  display: inline-block;
  width: 64px;
  height: 26px;
  flex: none;
  vertical-align: middle;
}
.uv-bounce__dot {
  position: absolute;
  top: 13px;
  left: 10%;
  width: 10px;
  height: 10px;
  border-radius: 50%;
  background: var(--accent);
  transform-origin: 50%;
  animation: uv-bounce-dot 0.5s alternate infinite ease;
  &:nth-child(2) {
    left: 44%;
    animation-delay: 0.2s;
  }
  &:nth-child(3) {
    left: auto;
    right: 10%;
    animation-delay: 0.3s;
  }
}
.uv-bounce__shadow {
  position: absolute;
  top: 24px;
  left: 10%;
  width: 10px;
  height: 3px;
  border-radius: 50%;
  background: rgba(184, 134, 11, 0.34);
  filter: blur(0.6px);
  transform-origin: 50%;
  animation: uv-bounce-shadow 0.5s alternate infinite ease;
  &:nth-child(5) {
    left: 44%;
    animation-delay: 0.2s;
  }
  &:nth-child(6) {
    left: auto;
    right: 10%;
    animation-delay: 0.3s;
  }
}
@keyframes uv-bounce-dot {
  0% {
    top: 13px;
    height: 4px;
    border-radius: 50px 50px 25px 25px;
    transform: scaleX(1.7);
  }
  40% {
    height: 10px;
    border-radius: 50%;
    transform: scaleX(1);
  }
  100% {
    top: 0;
  }
}
@keyframes uv-bounce-shadow {
  0% {
    transform: scaleX(1.5);
  }
  40% {
    transform: scaleX(1);
    opacity: 0.7;
  }
  100% {
    transform: scaleX(0.2);
    opacity: 0.4;
  }
}
@media (prefers-reduced-motion: reduce) {
  .uv-bounce__dot,
  .uv-bounce__shadow {
    animation: none;
  }
}
</style>
