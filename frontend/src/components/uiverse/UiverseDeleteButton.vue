<template>
  <button
    type="button"
    class="uv-delete"
    :data-label="label"
    :aria-label="label"
    :title="label"
    @click="$emit('click', $event)"
  >
    <svg class="uv-delete__icon" viewBox="0 0 448 512" aria-hidden="true">
      <path
        d="M135.2 17.7L128 32H32C14.3 32 0 46.3 0 64S14.3 96 32 96H416c17.7 0 32-14.3 32-32s-14.3-32-32-32H320l-7.2-14.3C307.4 6.8 296.3 0 284.2 0H163.8c-12.1 0-23.2 6.8-28.6 17.7zM416 128H32L53.2 467c1.6 25.3 22.6 45 47.9 45H346.9c25.3 0 46.3-19.7 47.9-45L416 128z"
      />
    </svg>
  </button>
</template>

<script setup>
/**
 * Uiverse · Hover-expand Delete Button（vinodjangid07 / smart-emu-83）
 * https://uiverse.io/vinodjangid07/smart-emu-83 — MIT License
 */
defineProps({ label: { type: String, default: '删除' } })
defineEmits(['click'])
</script>

<style scoped lang="scss">
.uv-delete {
  position: relative;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 34px;
  height: 34px;
  padding: 0;
  overflow: hidden;
  border: none;
  border-radius: 50%;
  background: var(--surface);
  color: var(--text-secondary);
  cursor: pointer;
  transition: width 0.3s var(--ease-out), border-radius 0.3s, background-color 0.3s;
  &::before {
    content: attr(data-label);
    position: absolute;
    top: -20px;
    font-family: var(--font-ui);
    font-size: 2px;
    font-weight: 600;
    color: #fbf8f1;
    opacity: 0;
    transition: transform 0.3s var(--ease-out), font-size 0.3s, opacity 0.3s;
  }
  &:hover,
  &:focus-visible {
    width: 88px;
    border-radius: 999px;
    background: var(--danger);
    color: #fbf8f1;
  }
  &:hover::before,
  &:focus-visible::before {
    font-size: 12px;
    opacity: 1;
    transform: translateY(30px);
  }
  &:hover .uv-delete__icon,
  &:focus-visible .uv-delete__icon {
    width: 26px;
    transform: translateY(55%) rotate(-8deg);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
}
.uv-delete__icon {
  width: 13px;
  transition: width 0.3s var(--ease-out), transform 0.3s var(--ease-out);
  path {
    fill: currentColor;
  }
}
@media (prefers-reduced-motion: reduce) {
  .uv-delete,
  .uv-delete__icon,
  .uv-delete::before {
    transition-duration: 0.01ms;
  }
}
</style>
