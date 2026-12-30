<template>
  <label
    class="ui-radio"
    :class="[attrs.class, { 'is-checked': checked, 'is-disabled': isDisabled }]"
    role="radio"
    :aria-checked="checked"
    :aria-disabled="isDisabled"
    @click.prevent="select"
  >
    <span class="ui-radio__dot" aria-hidden="true"></span>
    <span class="ui-radio__label"><slot /></span>
  </label>
</template>

<script setup>
import { computed, inject, useAttrs } from 'vue'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  value: { type: [String, Number, Boolean], default: undefined },
  label: { type: [String, Number, Boolean], default: undefined },
  disabled: { type: Boolean, default: false }
})
const group = inject('uiRadioGroup', null)
const attrs = useAttrs()
const radioValue = computed(() => (props.value !== undefined ? props.value : props.label))
const checked = computed(() => group?.value === radioValue.value)
const isDisabled = computed(() => props.disabled || !!group?.disabled)
function select() {
  if (isDisabled.value) return
  group?.select(radioValue.value)
}
</script>
