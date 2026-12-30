<template>
  <button
    type="button"
    class="uv-logout"
    :aria-label="label"
    :title="label"
    @click="$emit('click', $event)"
  >
    <span class="uv-logout__sign" aria-hidden="true">
      <svg viewBox="0 0 512 512">
        <path
          d="M377.9 105.9L500.7 228.7c7.2 7.2 11.3 17.1 11.3 27.3s-4.1 20.1-11.3 27.3L377.9 406.1c-6.4 6.4-15 9.9-24 9.9c-18.7 0-33.9-15.2-33.9-33.9l0-62.1-128 0c-17.7 0-32-14.3-32-32l0-64c0-17.7 14.3-32 32-32l128 0 0-62.1c0-18.7 15.2-33.9 33.9-33.9c9 0 17.6 3.6 24 9.9zM160 96L96 96c-17.7 0-32 14.3-32 32l0 256c0 17.7 14.3 32 32 32l64 0c17.7 0 32 14.3 32 32s-14.3 32-32 32l-64 0c-53 0-96-43-96-96L0 128C0 75 43 32 96 32l64 0c17.7 0 32 14.3 32 32s-14.3 32-32 32z"
        />
      </svg>
    </span>
    <span class="uv-logout__text">{{ label }}</span>
  </button>
</template>

<script setup>
/**
 * Uiverse · Hover-expand Logout Button（vinodjangid07 / thin-duck-22）
 * https://uiverse.io/vinodjangid07/thin-duck-22 — MIT License
 */
defineProps({ label: { type: String, default: '退出登录' } })
defineEmits(['click'])
</script>

<style scoped lang="scss">
.uv-logout {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: flex-start;
  width: 40px;
  height: 40px;
  padding: 0;
  overflow: hidden;
  border: none;
  border-radius: 50%;
  background: var(--accent-strong);
  cursor: pointer;
  box-shadow: 2px 2px 10px rgba(126, 89, 9, 0.2);
  transition-duration: 0.3s;
  transition-timing-function: var(--ease-out);
  &:hover,
  &:focus-visible {
    width: 118px;
    border-radius: 40px;
    background: #6b4a07;
  }
  &:active {
    transform: translate(2px, 2px);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
}
.uv-logout__sign {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 100%;
  flex: none;
  transition-duration: 0.3s;
  svg {
    width: 16px;
    height: 16px;
  }
  path {
    fill: #fbf8f1;
  }
}
.uv-logout__text {
  position: absolute;
  right: 0;
  width: 0;
  opacity: 0;
  color: #fbf8f1;
  font-family: var(--font-ui);
  font-size: 12.5px;
  font-weight: 600;
  white-space: nowrap;
  transition-duration: 0.3s;
}
.uv-logout:hover .uv-logout__sign,
.uv-logout:focus-visible .uv-logout__sign {
  width: 30%;
  padding-left: 14px;
}
.uv-logout:hover .uv-logout__text,
.uv-logout:focus-visible .uv-logout__text {
  width: 70%;
  padding-right: 10px;
  opacity: 1;
  text-align: center;
}
@media (prefers-reduced-motion: reduce) {
  .uv-logout,
  .uv-logout__sign,
  .uv-logout__text {
    transition-duration: 0.01ms;
  }
}
</style>
