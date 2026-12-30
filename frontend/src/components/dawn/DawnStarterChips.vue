<template>
  <div v-if="items.length" class="dawn-starters">
    <span class="dawn-starters__label">{{ label }}</span>
    <button
      v-for="(item, i) in items"
      :key="i"
      type="button"
      class="dawn-starters__chip"
      @click="$emit('pick', item)"
    >
      {{ item }}
    </button>
  </div>
</template>

<script setup>
/**
 * DawnUI · AI Smart Starters 本地化移植（开场建议胶囊）
 * Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
 * PolyForm Noncommercial License 1.0.0 — https://mcp.csuyincs.dpdns.org/LICENSE.md
 */
defineProps({
  items: { type: Array, default: () => [] },
  label: { type: String, default: '试试从这里开始' }
})
defineEmits(['pick'])
</script>

<style scoped lang="scss">
.dawn-starters {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 7px;
}
.dawn-starters__label {
  color: var(--text-muted);
  font-size: 12px;
}
.dawn-starters__chip {
  max-width: 100%;
  padding: 6px 11px;
  border: 0;
  border-radius: 12px;
  background: var(--surface);
  color: var(--text-primary);
  box-shadow: inset 0 0 0 1px var(--border);
  font: inherit;
  font-size: 13px;
  text-align: left;
  cursor: pointer;
  transition: background 0.2s, transform 0.25s cubic-bezier(0.34, 1.56, 0.64, 1);
  &::before {
    content: '→ ';
    color: var(--accent);
  }
  &:hover {
    background: var(--surface-hover);
  }
  &:active {
    transform: scale(0.97);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
}
</style>
