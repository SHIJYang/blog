<template>
  <div class="dawn-composer" :class="{ 'is-compact': compact, 'is-busy': busy }">
    <div class="dawn-composer__box">
      <div v-if="$slots.bubbles" class="dawn-composer__bubbles">
        <slot name="bubbles" />
      </div>
      <textarea
        ref="taRef"
        class="dawn-composer__ta"
        rows="1"
        :value="modelValue"
        :placeholder="placeholder"
        :disabled="disabled"
        @input="onInput"
        @keydown="onKeydown"
      ></textarea>
      <div class="dawn-composer__row">
        <button
          v-if="showAttach && !compact"
          type="button"
          class="dawn-composer__att"
          aria-label="发送图片"
          :disabled="disabled"
          @click="$emit('attach')"
        >
          <slot name="attach-icon"><Plus :size="18" /></slot>
        </button>
        <button
          type="button"
          class="dawn-composer__go"
          :disabled="!busy && (!modelValue || !modelValue.trim())"
          :aria-label="busy ? '停止生成' : '发送'"
          @click="onGo"
        >
          <svg viewBox="0 0 14 14" aria-hidden="true">
            <path d="M7 12V2M2.5 6.5L7 2l4.5 4.5" />
            <rect x="2.5" y="2.5" width="9" height="9" rx="2" />
          </svg>
        </button>
      </div>
    </div>
  </div>
</template>

<script setup>
/**
 * DawnUI · AI Prompt Composer 本地化移植（自适应 4 行 / 发送⇄停止变形 / busy 环）
 * Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
 * PolyForm Noncommercial License 1.0.0 — https://mcp.csuyincs.dpdns.org/LICENSE.md
 */
import { nextTick, onMounted, ref, watch } from 'vue'
import { Plus } from 'lucide-vue-next'

const props = defineProps({
  modelValue: { type: String, default: '' },
  placeholder: { type: String, default: '发消息…' },
  busy: { type: Boolean, default: false },
  disabled: { type: Boolean, default: false },
  compact: { type: Boolean, default: false },
  showAttach: { type: Boolean, default: false }
})
const emit = defineEmits(['update:modelValue', 'send', 'stop', 'attach'])

const taRef = ref(null)

function fit() {
  const ta = taRef.value
  if (!ta) return
  ta.style.height = 'auto'
  const lh = parseFloat(getComputedStyle(ta).lineHeight) || 22
  const h = Math.min(ta.scrollHeight, lh * 4)
  ta.style.height = `${Math.max(lh, h)}px`
  ta.style.overflowY = ta.scrollHeight > lh * 4 ? 'auto' : 'hidden'
}

function onInput(e) {
  emit('update:modelValue', e.target.value)
  fit()
}

function onKeydown(e) {
  if (e.key === 'Enter' && !e.shiftKey && !e.isComposing) {
    e.preventDefault()
    if (!props.busy) submit()
  }
}

function submit() {
  const text = (props.modelValue || '').trim()
  if (!text || props.busy) return
  emit('send', text)
}

function onGo() {
  if (props.busy) emit('stop')
  else submit()
}

watch(
  () => props.modelValue,
  () => nextTick(fit)
)
onMounted(fit)
</script>

<style scoped lang="scss">
.dawn-composer {
  width: 100%;
  font-family: var(--font-ui);
  color: var(--text-primary);
}
.dawn-composer__box {
  display: flex;
  flex-direction: column;
  gap: 8px;
  padding: 8px 8px 8px 12px;
  border: 1px solid var(--border);
  border-radius: 12px;
  background: var(--bg-elevated);
  transition: border-color 0.18s;
  &:focus-within {
    border-color: var(--accent);
  }
}
.dawn-composer__bubbles {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}
.dawn-composer__ta {
  all: unset;
  display: block;
  width: 100%;
  min-height: 22px;
  max-height: 88px;
  box-sizing: border-box;
  resize: none;
  font: inherit;
  font-size: 15px;
  line-height: 22px;
  color: var(--text-primary);
  white-space: pre-wrap;
  word-break: break-word;
  overflow-y: auto;
  &::placeholder {
    color: var(--text-muted);
  }
}
.dawn-composer__row {
  display: flex;
  align-items: center;
  gap: 8px;
}
.dawn-composer__att {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 40px;
  height: 40px;
  padding: 0;
  border: 1px solid var(--border);
  border-radius: 10px;
  background: var(--surface);
  color: var(--text-secondary);
  line-height: 1;
  cursor: pointer;
  transition: background-color 0.18s, color 0.18s;
  &:hover:not(:disabled) {
    background: var(--surface-hover);
    color: var(--text-primary);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
  &:disabled {
    opacity: 0.4;
    cursor: default;
  }
}
.dawn-composer__go {
  position: relative;
  display: grid;
  place-items: center;
  width: 40px;
  height: 40px;
  flex: none;
  margin-left: auto;
  padding: 0;
  border: 1px solid var(--ui-primary-border, #bd953d);
  border-radius: 10px;
  background: var(--ui-primary-bg, #dfc070);
  color: var(--ui-primary-text, #382805);
  cursor: pointer;
  transition: background-color 0.18s, opacity 0.18s;
  &:hover:not(:disabled) {
    background: var(--ui-primary-hover, #d2af58);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
  &:disabled {
    opacity: 0.39;
    cursor: default;
  }
  svg {
    width: 18px;
    height: 18px;
    overflow: visible;
  }
  path {
    fill: none;
    stroke: currentColor;
    stroke-width: 2;
    stroke-linecap: round;
    stroke-linejoin: round;
    transition: opacity 0.18s;
  }
  rect {
    fill: currentColor;
    opacity: 0;
    transform: scale(0.4);
    transform-origin: 7px 7px;
    transition: opacity 0.18s, transform 0.2s;
  }
}
.is-busy .dawn-composer__go {
  path {
    opacity: 0;
  }
  rect {
    opacity: 1;
    transform: none;
  }
  &::before {
    content: '';
    position: absolute;
    inset: -3px;
    border-radius: 12px;
    border: 2px solid transparent;
    border-top-color: var(--accent);
    animation: dawn-spin 1s linear infinite;
  }
}
.is-compact .dawn-composer__box {
  flex-direction: row;
  align-items: flex-end;
}
@keyframes dawn-spin {
  to {
    transform: rotate(360deg);
  }
}
@media (prefers-reduced-motion: reduce) {
  .dawn-composer__go rect,
  .is-busy .dawn-composer__go::before {
    animation: none;
    transition: none;
  }
}
</style>
