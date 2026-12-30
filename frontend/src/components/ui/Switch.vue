<template>
  <button
    type="button"
    class="ui-switch"
    :class="{ 'is-checked': checked, 'is-disabled': disabled }"
    role="switch"
    :aria-checked="checked"
    :disabled="disabled"
    :title="activeText || inactiveText || undefined"
    @click="toggle"
  ></button>
</template>

<script setup>
import { computed } from 'vue'

const props = defineProps({
  modelValue: { type: [Boolean, Number, String], default: false },
  activeValue: { type: [Boolean, Number, String], default: true },
  inactiveValue: { type: [Boolean, Number, String], default: false },
  disabled: { type: Boolean, default: false },
  loading: { type: Boolean, default: false },
  activeText: { type: String, default: '' },
  inactiveText: { type: String, default: '' },
  inlinePrompt: { type: Boolean, default: false }
})
const emit = defineEmits(['update:modelValue', 'change'])

const checked = computed(() => {
  if (props.activeValue === true && props.inactiveValue === false) return !!props.modelValue
  return props.modelValue === props.activeValue
})
function toggle() {
  if (props.disabled || props.loading) return
  const next = checked.value ? props.inactiveValue : props.activeValue
  emit('update:modelValue', next)
  emit('change', next)
}
</script>
