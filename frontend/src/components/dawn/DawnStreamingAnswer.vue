<template>
  <div class="dawn-answer" :class="{ 'is-streaming': streaming, 'is-stopped': stopped }">
    <div class="dawn-answer__body">
      <slot name="before" />
      <span class="dawn-answer__text">{{ content }}</span>
      <i v-if="streaming" class="dawn-answer__caret" aria-hidden="true"></i>
    </div>
    <div v-if="streaming || stopped || content" class="dawn-answer__foot">
      <small>{{ streaming ? (footnote || '正在回应…') : stopped ? '已停止生成' : '' }}</small>
      <button v-if="streaming" type="button" class="dawn-answer__btn" @click="$emit('stop')">
        <i class="dawn-answer__stop-mark" aria-hidden="true"></i>停止
      </button>
      <button
        v-if="!streaming && content"
        type="button"
        class="dawn-answer__btn"
        @click="copyAnswer"
      >
        {{ copied ? '已复制' : '复制' }}
      </button>
    </div>
  </div>
</template>

<script setup>
/**
 * DawnUI · AI Streaming Answer 本地化移植（跟随式文本、闪烁光标、停止/复制）
 * Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
 * PolyForm Noncommercial License 1.0.0 — https://mcp.csuyincs.dpdns.org/LICENSE.md
 */
import { ref } from 'vue'

const props = defineProps({
  content: { type: String, default: '' },
  streaming: { type: Boolean, default: false },
  stopped: { type: Boolean, default: false },
  footnote: { type: String, default: '' }
})
defineEmits(['stop'])

const copied = ref(false)

async function copyAnswer() {
  try {
    await navigator.clipboard?.writeText(props.content || '')
    copied.value = true
    setTimeout(() => {
      copied.value = false
    }, 1400)
  } catch {
    copied.value = false
  }
}
</script>

<style scoped lang="scss">
.dawn-answer {
  display: flex;
  flex-direction: column;
  gap: 8px;
  color: var(--text-primary);
  font-size: 14px;
  line-height: 1.65;
}
.dawn-answer__body {
  white-space: pre-wrap;
  word-break: break-word;
}
.dawn-answer__caret {
  display: inline-block;
  width: 7px;
  height: 14px;
  margin-left: 2px;
  vertical-align: -2px;
  border-radius: 2px;
  background: var(--accent);
  animation: dawn-caret 1s steps(1) infinite;
}
.dawn-answer__foot {
  display: flex;
  align-items: center;
  gap: 8px;
  padding-top: 8px;
  border-top: 1px solid var(--border-subtle);
  small {
    flex: 1;
    min-width: 0;
    overflow: hidden;
    text-overflow: ellipsis;
    white-space: nowrap;
    color: var(--text-muted);
    font-size: 12px;
  }
}
.dawn-answer__btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 28px;
  padding: 0 13px;
  border: 0;
  border-radius: 14px;
  background: var(--bg-elevated);
  color: var(--text-secondary);
  box-shadow: inset 0 0 0 1px var(--border);
  font: inherit;
  font-size: 13px;
  white-space: nowrap;
  cursor: pointer;
  transition: background 0.2s, transform 0.2s cubic-bezier(0.34, 1.56, 0.64, 1);
  &:hover {
    background: var(--surface);
    color: var(--text-primary);
  }
  &:active {
    transform: scale(0.95);
  }
  &:focus-visible {
    outline: 2px solid var(--accent);
    outline-offset: 2px;
  }
}
.dawn-answer__stop-mark {
  display: inline-block;
  width: 8px;
  height: 8px;
  border-radius: 2px;
  background: currentColor;
}
@keyframes dawn-caret {
  50% {
    opacity: 0.15;
  }
}
@media (prefers-reduced-motion: reduce) {
  .dawn-answer__caret {
    animation: none;
  }
}
</style>
