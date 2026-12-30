<template>
  <div class="ui-input-number" :class="attrs.class" :style="attrs.style">
    <button type="button" class="ui-input-number__btn" :disabled="disabled" @click="stepBy(-1)">−</button>
    <input
      class="ui-input-number__input"
      type="number"
      :value="modelValue ?? ''"
      :placeholder="placeholder"
      :min="min"
      :max="max"
      :step="step"
      :disabled="disabled"
      @input="onInput"
      @change="onChange"
    />
    <button type="button" class="ui-input-number__btn" :disabled="disabled" @click="stepBy(1)">+</button>
  </div>
</template>

<script setup>
import { useAttrs } from 'vue'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  modelValue: { type: [Number, String, null], default: undefined },
  min: { type: Number, default: -Infinity },
  max: { type: Number, default: Infinity },
  step: { type: Number, default: 1 },
  placeholder: { type: String, default: '' },
  disabled: { type: Boolean, default: false }
})
const attrs = useAttrs()
const emit = defineEmits(['update:modelValue', 'change'])

function parse(raw) {
  if (raw === '' || raw === null || raw === undefined) return undefined
  const n = Number(raw)
  return Number.isFinite(n) ? n : undefined
}
function clamp(n) {
  if (n === undefined) return undefined
  return Math.min(props.max, Math.max(props.min, n))
}
function onInput(event) {
  const value = parse(event.target.value)
  emit('update:modelValue', value)
}
function onChange(event) {
  const value = parse(event.target.value)
  emit('change', value)
}
function stepBy(dir) {
  if (props.disabled) return
  const base = Number.isFinite(Number(props.modelValue)) ? Number(props.modelValue) : Number(props.min) || 0
  const next = clamp(base + dir * props.step)
  emit('update:modelValue', next)
  emit('change', next)
}
</script>
