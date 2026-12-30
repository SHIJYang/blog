<template>
  <div v-if="items.length" class="dawn-memory">
    <button
      v-for="(item, i) in visible"
      :key="item.memoryId ?? i"
      type="button"
      class="dawn-memory__chip"
      :title="item.snippet || item.title || ''"
      @click="$emit('select', item)"
    >
      <svg class="dawn-memory__ring" viewBox="0 0 20 20" aria-hidden="true">
        <circle class="tr" cx="10" cy="10" r="8" />
        <circle class="rg" cx="10" cy="10" r="8" />
      </svg>
      <b>{{ label }}</b>
      <span>{{ item.title || item.snippet || `记忆 #${item.memoryId ?? i + 1}` }}</span>
    </button>
  </div>
</template>

<script setup>
/**
 * DawnUI · AI Memory Chips 本地化移植（记忆来源胶囊）
 * Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
 * PolyForm Noncommercial License 1.0.0 — https://mcp.csuyincs.dpdns.org/LICENSE.md
 */
import { computed } from 'vue'

const props = defineProps({
  items: { type: Array, default: () => [] },
  label: { type: String, default: '记忆' },
  limit: { type: Number, default: 3 }
})
defineEmits(['select'])

const visible = computed(() => (Array.isArray(props.items) ? props.items.slice(0, props.limit) : []))
</script>

<style scoped lang="scss">
.dawn-memory {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  align-items: center;
}
.dawn-memory__chip {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  max-width: 100%;
  height: 32px;
  padding: 0 12px 0 10px;
  border: 0;
  border-radius: 16px;
  background: var(--bg-elevated);
  box-shadow: inset 0 0 0 1px var(--border);
  color: var(--text-primary);
  font: inherit;
  font-size: 12.5px;
  cursor: pointer;
  animation: dawn-memory-in 0.4s cubic-bezier(0.2, 0.8, 0.2, 1);
  transition: background 0.2s, transform 0.25s cubic-bezier(0.34, 1.56, 0.64, 1);
  &:hover {
    background: var(--surface);
  }
  &:active {
    transform: scale(0.97);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
  b {
    white-space: nowrap;
    font-weight: 600;
  }
  span {
    min-width: 0;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
    color: var(--text-secondary);
  }
}
.dawn-memory__ring {
  flex: none;
  width: 16px;
  height: 16px;
  transform: rotate(-90deg);
  circle {
    fill: none;
    stroke-width: 2;
  }
  .tr {
    stroke: var(--border);
  }
  .rg {
    stroke: var(--accent);
  }
}
@keyframes dawn-memory-in {
  from {
    opacity: 0;
    transform: translateY(8px);
  }
}
@media (prefers-reduced-motion: reduce) {
  .dawn-memory__chip {
    animation: none;
  }
}
</style>
