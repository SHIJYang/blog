<template>
  <button
    type="button"
    class="uv-delete"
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
 * Uiverse · Delete Icon Button（vinodjangid07 / smart-emu-83）
 * https://uiverse.io/vinodjangid07/smart-emu-83 — MIT License
 * 纸金规范：44×44 触控、圆角 10、淡红底红字表示危险操作。
 */
defineProps({ label: { type: String, default: '删除' } })
defineEmits(['click'])
</script>

<style scoped lang="scss">
.uv-delete {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 44px;
  height: 44px;
  padding: 0;
  border: 1px solid transparent;
  border-radius: 10px;
  background: transparent;
  color: var(--text-secondary);
  cursor: pointer;
  transition: background-color 0.18s, color 0.18s, border-color 0.18s;
  &:hover,
  &:focus-visible {
    background: rgba(180, 69, 47, 0.1);
    border-color: rgba(180, 69, 47, 0.3);
    color: var(--danger);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
}
.uv-delete__icon {
  width: 18px;
  height: 18px;
  path {
    fill: currentColor;
  }
}
</style>
