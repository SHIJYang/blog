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
      <ArrowRight :size="18" class="dawn-starters__arrow" aria-hidden="true" />
      <span>{{ item }}</span>
    </button>
  </div>
</template>

<script setup>
/**
 * DawnUI · AI Smart Starters 本地化移植（开场建议胶囊）
 * Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
 * PolyForm Noncommercial License 1.0.0 — https://mcp.csuyincs.dpdns.org/LICENSE.md
 */
import { ArrowRight } from 'lucide-vue-next'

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
  gap: 8px;
}
.dawn-starters__label {
  color: var(--text-muted);
  font-size: 12px;
}
.dawn-starters__chip {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  max-width: 100%;
  min-height: 40px;
  padding: 0 12px;
  border: 1px solid var(--border);
  border-radius: 10px;
  background: var(--bg-elevated);
  color: var(--text-primary);
  font: inherit;
  font-size: 14px;
  font-weight: 500;
  text-align: left;
  cursor: pointer;
  transition: background-color 0.18s, border-color 0.18s;
  &:hover {
    background: var(--surface);
    border-color: var(--accent-medium);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
}
.dawn-starters__arrow {
  flex: none;
  color: var(--accent-strong);
}
</style>
