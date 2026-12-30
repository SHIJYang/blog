<template>
  <div class="uv-field" :class="{ 'is-invalid': invalid }">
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
      placeholder=" "
      @input="onInput"
      @blur="$emit('blur', $event)"
    />
    <label class="uv-field__label" :for="id">{{ label }}</label>
  </div>
</template>

<script setup>
/**
 * Uiverse · Material Floating Label Input（alexruix / slippery-snail-18）
 * https://uiverse.io/alexruix/slippery-snail-18 — MIT License
 * 配色适配纸金奶油主题。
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
  position: relative;
  width: 100%;
}
.uv-field__input {
  box-sizing: border-box;
  width: 100%;
  padding: 20px 14px 6px;
  font-family: var(--font-ui);
  font-size: 15px;
  line-height: 1.4;
  color: var(--text-primary);
  background: transparent;
  border: 1.5px solid var(--border);
  border-radius: 14px;
  outline: none;
  transition:
    border-color 0.18s cubic-bezier(0.4, 0, 0.2, 1),
    box-shadow 0.18s cubic-bezier(0.4, 0, 0.2, 1),
    background-color 0.18s;
  &:hover {
    border-color: #c9bfae;
  }
  &:focus {
    border-color: var(--accent);
    background: rgba(184, 134, 11, 0.035);
    box-shadow: 0 0 0 3px var(--accent-soft);
  }
}
.uv-field__label {
  position: absolute;
  left: 14px;
  top: 50%;
  transform: translateY(-50%) scale(1);
  transform-origin: left center;
  padding: 0 3px;
  font-family: var(--font-ui);
  font-size: 14px;
  color: var(--text-muted);
  pointer-events: none;
  transition:
    transform 0.16s cubic-bezier(0.4, 0, 0.2, 1),
    color 0.16s cubic-bezier(0.4, 0, 0.2, 1),
    background-color 0.16s;
}
.uv-field__input:focus ~ .uv-field__label,
.uv-field__input:not(:placeholder-shown) ~ .uv-field__label {
  transform: translateY(-160%) scale(0.82);
  background: var(--bg);
  color: var(--accent-strong);
}
.uv-field.is-invalid .uv-field__input {
  border-color: var(--danger);
  &:focus {
    border-color: var(--danger);
    box-shadow: 0 0 0 3px rgba(180, 69, 47, 0.12);
  }
}
.uv-field.is-invalid .uv-field__label,
.uv-field.is-invalid .uv-field__input:focus ~ .uv-field__label {
  color: var(--danger);
}
</style>
