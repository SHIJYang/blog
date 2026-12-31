<template>
  <div :class="['cf', { compact }]">
    <div class="cf-fields" v-if="!compact">
      <div class="cf-field">
        <label class="cf-label" for="cf-nickname">昵称</label>
        <UiInput
          id="cf-nickname"
          v-model="form.nickname"
          type="text"
          :maxlength="24"
          autocomplete="nickname"
          placeholder="昵称（选填）"
        />
      </div>
      <div class="cf-field">
        <label class="cf-label" for="cf-email">邮箱</label>
        <UiInput
          id="cf-email"
          v-model="form.email"
          :class="{ 'has-error': emailError }"
          type="email"
          :maxlength="64"
          autocomplete="email"
          placeholder="邮箱（选填，不公开）"
        />
        <span v-if="emailError" class="cf-error">{{ emailError }}</span>
      </div>
    </div>

    <div class="cf-field cf-textarea-field">
      <UiInput
        v-model="form.content"
        type="textarea"
        :rows="compact ? 2 : 4"
        :maxlength="2000"
        :placeholder="placeholder"
        :aria-label="compact ? '回复内容' : '评论内容'"
        @focus="focused = true"
        @blur="focused = false"
        @keydown.ctrl.enter.prevent="submit"
        @keydown.meta.enter.prevent="submit"
      />
      <span class="cf-count" v-if="focused || form.content.length">{{ form.content.length }} / 2000</span>
    </div>

    <Transition name="bar">
      <div class="cf-bar" v-if="focused || compact || form.content.length">
        <UiButton v-if="compact" size="small" @click="cancel">取消</UiButton>
        <UiButton type="primary" size="small" :loading="loading" :disabled="!canSubmit" @click="submit">
          <Send v-if="!loading" :size="18" />
          {{ loading ? '发送中…' : '发表' }}
        </UiButton>
      </div>
    </Transition>
  </div>
</template>

<script setup>
import { ref, reactive, computed } from 'vue'
import { Send } from 'lucide-vue-next'

const props = defineProps({
  placeholder: { type: String, default: '写下你的评论...' },
  compact: { type: Boolean, default: false },
  loading: { type: Boolean, default: false },
})

const emit = defineEmits(['submit', 'cancel'])
const focused = ref(false)
const form = reactive({ nickname: '', email: '', content: '' })

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

const emailError = computed(() => {
  const v = form.email.trim()
  if (!v) return ''
  return EMAIL_RE.test(v) ? '' : '邮箱格式不正确'
})

const canSubmit = computed(
  () => !!form.content.trim() && !emailError.value && !props.loading
)

function submit() {
  if (!canSubmit.value) return
  emit('submit', {
    nickname: form.nickname.trim(),
    email: form.email.trim(),
    content: form.content.trim(),
  })
}

/** 由父组件在提交成功后调用，避免请求失败时把用户写的内容清空 */
function clear() {
  form.content = ''
  focused.value = false
  // 输入框仍聚焦时 Vue 会跳过一次 value 同步（保护光标），这里主动失焦
  const el = document.activeElement
  if (el && el.tagName === 'TEXTAREA') el.blur()
}

function cancel() {
  form.content = ''
  focused.value = false
  emit('cancel')
}

defineExpose({ clear })
</script>

<style lang="scss" scoped>
.cf:not(.compact) {
  padding: 24px;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 12px;
}

.cf.compact {
  margin-top: 16px;
}

.cf-fields {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 16px;
  margin-bottom: 16px;
}

.cf-field {
  display: flex;
  flex-direction: column;
  gap: 8px;
  position: relative;
}

.cf-textarea-field {
  position: relative;
}

.cf-label {
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 500;
  color: var(--text-primary);
}

.cf-error {
  font-family: var(--font-ui);
  font-size: 12px;
  color: var(--danger);
}

.cf-count {
  position: absolute;
  bottom: 8px;
  right: 12px;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
  pointer-events: none;
}

.cf-bar {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: 8px;
  margin-top: 16px;
}

.bar-enter-active {
  transition: opacity 0.2s ease, transform 0.2s ease;
}

.bar-leave-active {
  transition: opacity 0.16s ease, transform 0.16s ease;
}

.bar-enter-from,
.bar-leave-to {
  opacity: 0;
  transform: translateY(-6px);
}

@media (max-width: 640px) {
  .cf-fields {
    grid-template-columns: 1fr;
  }

  .cf:not(.compact) {
    padding: 16px;
  }
}
</style>
