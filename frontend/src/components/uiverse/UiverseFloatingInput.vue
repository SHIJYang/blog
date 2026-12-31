<template>
  <div class="uv-field" :class="{ 'is-invalid': invalid }">
    <label class="uv-field__label" :for="id">{{ label }}</label>
    <input
      :id="id"
      class="uv-field__input"
      :value="modelValue"
      :type="type"
      :name="name"
      :autocomplete="autocomplete"
      :maxlength="maxlength"
      :inputmode="inputmode"
      :aria-invalid="invalid || undefined"
      :aria-describedby="describedby || undefined"
      @input="onInput"
      @blur="$emit('blur', $event)"
    />
  </div>
</template>

<script setup>
/**
 * 常驻标签输入框（纸金规范）：标签在上，输入框高 48、圆角 10。
 * 保留原组件 API，供登录/注册表单复用。
 */
const props = defineProps({
  id: { type: String, required: true },
  label: { type: String, required: true },
  modelValue: { type: String, default: '' },
  modelModifiers: { type: Object, default: () => ({}) },
  type: { type: String, default: 'text' },
  name: { type: String, default: '' },
  autocomplete: { type: String, default: '' },
  maxlength: { type: [String, Number], default: undefined },
  inputmode: { type: String, default: undefined },
  invalid: { type: Boolean, default: false },
  describedby: { type: String, default: '' }
})
const emit = defineEmits(['update:modelValue', 'blur'])
function onInput(event) {
  const raw = event.target.value
  emit('update:modelValue', props.modelModifiers?.trim ? raw.trim() : raw)
}
</script>

<style scoped lang="scss">
.uv-field {
  display: flex;
  flex-direction: column;
  gap: 8px;
  width: 100%;
}
.uv-field__label {
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 500;
  line-height: 1.4;
  color: var(--text-primary);
}
.uv-field__input {
  box-sizing: border-box;
  width: 100%;
  height: 48px;
  padding: 0 12px;
  font-family: var(--font-ui);
  font-size: 15px;
  line-height: 1.5;
  color: var(--text-primary);
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 10px;
  outline: none;
  transition: border-color 0.18s, box-shadow 0.18s;
  &::placeholder {
    color: var(--text-muted);
    font-size: 14px;
  }
  &:hover {
    border-color: #cfc5b3;
  }
  &:focus {
    border-color: var(--accent);
    box-shadow: 0 0 0 2px var(--accent-soft);
  }
}
.uv-field.is-invalid .uv-field__input {
  border-color: var(--danger);
  &:focus {
    border-color: var(--danger);
    box-shadow: 0 0 0 2px rgba(180, 69, 47, 0.12);
  }
}
.uv-field.is-invalid .uv-field__label {
  color: var(--danger);
}
</style>
