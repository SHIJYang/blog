<template>
  <label
    class="ui-checkbox"
    :class="[attrs.class, { 'is-checked': checked, 'is-disabled': isDisabled }]"
    role="checkbox"
    :aria-checked="checked"
    :aria-disabled="isDisabled"
    @click.prevent="toggle"
  >
    <span class="ui-checkbox__box" aria-hidden="true">
      <Check v-if="checked" :size="14" :stroke-width="3" />
    </span>
    <span class="ui-checkbox__label"><slot /></span>
  </label>
</template>

<script setup>
import { computed, inject, useAttrs } from 'vue'
import { Check } from 'lucide-vue-next'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  value: { type: [String, Number, Boolean], default: undefined },
  label: { type: [String, Number, Boolean], default: undefined },
  modelValue: { type: Boolean, default: undefined },
  disabled: { type: Boolean, default: false }
})
const group = inject('uiCheckboxGroup', null)
const attrs = useAttrs()
const boxValue = computed(() => (props.value !== undefined ? props.value : props.label))
const isDisabled = computed(() => props.disabled || !!group?.disabled)
const checked = computed(() =>
  group ? (group.values || []).includes(boxValue.value) : !!props.modelValue
)
function toggle() {
  if (isDisabled.value) return
  if (group) group.toggle(boxValue.value, !checked.value)
}
</script>
