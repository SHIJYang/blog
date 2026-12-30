<template>
  <div class="ui-radio-group" :class="[attrs.class, { 'is-disabled': disabled }]" :style="attrs.style">
    <slot />
  </div>
</template>

<script setup>
import { provide, useAttrs } from 'vue'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  modelValue: { type: [String, Number, Boolean], default: '' },
  disabled: { type: Boolean, default: false }
})
const emit = defineEmits(['update:modelValue', 'change'])
const attrs = useAttrs()

provide('uiRadioGroup', {
  get value() { return props.modelValue },
  get disabled() { return props.disabled },
  select(value) {
    if (props.disabled) return
    emit('update:modelValue', value)
    emit('change', value)
  }
})
</script>
