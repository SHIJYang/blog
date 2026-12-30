<template>
  <li class="dawn-tool" :class="{ 'is-open': open, 'is-run': status === 'run', 'is-error': status === 'error' }">
    <button
      type="button"
      class="dawn-tool__row"
      :aria-expanded="expandable ? open : undefined"
      @click="toggle"
    >
      <span class="dawn-tool__icon" aria-hidden="true">
        <svg v-if="status === 'error'" viewBox="0 0 16 16"><path d="M4.5 4.5l7 7M11.5 4.5l-7 7" /></svg>
        <svg v-else-if="status === 'run'" viewBox="0 0 16 16"><circle cx="8" cy="8" r="5" /></svg>
        <svg v-else viewBox="0 0 16 16"><path d="M3.5 8.5l3 3 6-7" /></svg>
      </span>
      <b class="dawn-tool__title">{{ displayLabel }}</b>
      <span class="dawn-tool__right">
        <span v-if="count" class="dawn-tool__count">{{ count }}</span>
        <span v-if="elapsedText" class="dawn-tool__elapsed">{{ elapsedText }}</span>
        <i v-if="expandable" class="dawn-tool__chev" aria-hidden="true"></i>
      </span>
      <span v-if="detail" class="dawn-tool__detail">{{ detail }}</span>
    </button>
    <div v-if="expandable && open" class="dawn-tool__raw">
      <pre v-if="rawRequest"><u>request</u>{{ pretty(rawRequest) }}</pre>
      <pre v-if="rawResponse"><u>response</u>{{ pretty(rawResponse) }}</pre>
    </div>
  </li>
</template>

<script setup>
/**
 * DawnUI · AI Tool Call 本地化移植（运行中扫光 / 完成耗时 / 点击展开原始参数）
 * Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
 * PolyForm Noncommercial License 1.0.0 — https://mcp.csuyincs.dpdns.org/LICENSE.md
 */
import { computed, ref } from 'vue'

const props = defineProps({
  name: { type: String, default: '' },
  label: { type: String, default: '' },
  detail: { type: String, default: '' },
  count: { type: [String, Number], default: '' },
  elapsedMs: { type: Number, default: 0 },
  status: { type: String, default: 'done' },
  rawRequest: { type: [Object, String, null], default: null },
  rawResponse: { type: [Object, String, null], default: null }
})

const TOOL_LABELS = {
  search_memories: '检索记忆',
  list_recent_memories: '近期记忆',
  search_ideas: '检索想法'
}
const open = ref(false)
const displayLabel = computed(() => props.label || TOOL_LABELS[props.name] || props.name || '工具调用')
const expandable = computed(() => props.rawRequest != null || props.rawResponse != null)
const elapsedText = computed(() => {
  if (props.status === 'run' || !props.elapsedMs) return ''
  const sec = props.elapsedMs / 1000
  return sec >= 10 ? `${sec.toFixed(0)}s` : `${sec.toFixed(1)}s`
})
function toggle() {
  if (expandable.value) open.value = !open.value
}
function pretty(value) {
  if (value == null) return ''
  if (typeof value === 'string') return value
  try {
    return JSON.stringify(value, null, 2)
  } catch {
    return String(value)
  }
}
</script>

<style scoped lang="scss">
.dawn-tool {
  list-style: none;
  margin: 0;
  border-radius: 12px;
  background: var(--bg-elevated);
  box-shadow: inset 0 0 0 1px var(--border);
  overflow: hidden;
  animation: dawn-tool-in 0.45s cubic-bezier(0.2, 0.8, 0.2, 1) backwards;
  + .dawn-tool {
    margin-top: 6px;
  }
}
.dawn-tool__row {
  all: unset;
  box-sizing: border-box;
  display: grid;
  grid-template-columns: 26px 1fr auto;
  column-gap: 10px;
  align-items: center;
  width: 100%;
  padding: 8px 10px;
  cursor: default;
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: -2px;
    border-radius: 12px;
  }
}
.is-open > .dawn-tool__row,
.dawn-tool:has(.dawn-tool__chev) > .dawn-tool__row {
  cursor: pointer;
}
.dawn-tool__icon {
  grid-row: span 2;
  position: relative;
  display: grid;
  place-items: center;
  width: 26px;
  height: 26px;
  border-radius: 8px;
  background: var(--surface);
  color: var(--accent-strong);
  svg {
    width: 14px;
    height: 14px;
    fill: none;
    stroke: currentColor;
    stroke-width: 1.5;
    stroke-linecap: round;
    stroke-linejoin: round;
  }
}
.is-run .dawn-tool__icon::after {
  content: '';
  position: absolute;
  inset: -2px;
  border-radius: 10px;
  border: 1.5px solid transparent;
  border-top-color: var(--accent);
  border-right-color: var(--accent);
  animation: dawn-tool-spin 1s linear infinite;
}
.is-error .dawn-tool__icon {
  color: var(--danger);
}
.is-error .dawn-tool__icon svg {
  stroke: var(--danger);
}
.dawn-tool__title {
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  font-size: 13px;
  font-weight: 600;
  color: var(--text-primary);
}
.is-run .dawn-tool__title {
  background: linear-gradient(90deg, #9b8f7a 40%, var(--accent-strong) 50%, #9b8f7a 60%) 0 0 / 300% 100%;
  -webkit-background-clip: text;
  background-clip: text;
  color: transparent;
  animation: dawn-tool-sweep 1.6s linear infinite;
}
.dawn-tool__right {
  justify-self: end;
  display: inline-flex;
  align-items: center;
  gap: 7px;
  color: var(--text-secondary);
  font-size: 12px;
  font-variant-numeric: tabular-nums;
  white-space: nowrap;
}
.dawn-tool__count {
  color: var(--accent-strong);
}
.dawn-tool__elapsed {
  color: var(--text-muted);
  font-size: 11.5px;
}
.dawn-tool__chev {
  width: 6px;
  height: 6px;
  border: solid var(--text-muted);
  border-width: 0 1.5px 1.5px 0;
  transform: rotate(-45deg);
  transition: transform 0.25s;
}
.is-open .dawn-tool__chev {
  transform: rotate(45deg) translate(-2px, -1px);
}
.dawn-tool__detail {
  grid-column: 2 / 4;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  color: var(--text-muted);
  font: 11.5px/1.3 var(--font-mono, ui-monospace, Menlo, Consolas, monospace);
}
.dawn-tool__raw {
  padding: 0 10px 10px;
  pre {
    margin: 0;
    padding: 8px 10px;
    max-height: 140px;
    overflow: auto;
    border-radius: 8px;
    background: var(--bg);
    box-shadow: inset 0 0 0 1px var(--border);
    color: var(--text-secondary);
    font: 11px/15px var(--font-mono, ui-monospace, Menlo, Consolas, monospace);
    white-space: pre-wrap;
    word-break: break-word;
    + pre {
      margin-top: 6px;
    }
    u {
      display: block;
      margin-top: 6px;
      color: var(--text-muted);
      font-size: 10px;
      letter-spacing: 0.06em;
      text-decoration: none;
      text-transform: uppercase;
      &:first-child {
        margin-top: 0;
      }
    }
  }
}
@keyframes dawn-tool-in {
  from {
    opacity: 0;
    transform: translateY(8px);
  }
}
@keyframes dawn-tool-spin {
  to {
    transform: rotate(360deg);
  }
}
@keyframes dawn-tool-sweep {
  from {
    background-position: 100% 0;
  }
  to {
    background-position: 0 0;
  }
}
@media (prefers-reduced-motion: reduce) {
  .dawn-tool,
  .is-run .dawn-tool__icon::after,
  .is-run .dawn-tool__title {
    animation: none;
  }
  .is-run .dawn-tool__title {
    color: var(--accent-strong);
    background: none;
    -webkit-background-clip: border-box;
    background-clip: border-box;
  }
}
</style>
