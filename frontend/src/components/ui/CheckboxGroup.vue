<template>
  <div class="ui-checkbox-group" :class="attrs.class" :style="attrs.style">
    <slot />
  </div>
</template>

<script setup>
import { provide, useAttrs } from 'vue'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  modelValue: { type: Array, default: () => [] },
  disabled: { type: Boolean, default: false }
})
const emit = defineEmits(['update:modelValue', 'change'])
const attrs = useAttrs()

provide('uiCheckboxGroup', {
  get values() { return props.modelValue || [] },
  get disabled() { return props.disabled },
  toggle(value, checked) {
    if (props.disabled) return
    const current = [...(props.modelValue || [])]
    const idx = current.indexOf(value)
    const next = checked
      ? (idx >= 0 ? current : [...current, value])
      : current.filter((v) => v !== value)
    emit('update:modelValue', next)
    emit('change', next)
  }
})
</script>
