<template>
  <div
    class="ui-form-item"
    :class="{ 'is-error': !!error, 'is-required': isRequired }"
  >
    <label
      v-if="label"
      class="ui-form-item__label"
      :style="{ width: labelStyle }"
    >
      <span v-if="isRequired" class="ui-form-item__required">*</span>{{ label }}
    </label>
    <div class="ui-form-item__content">
      <slot />
      <div v-if="error" class="ui-form-item__error">{{ error }}</div>
    </div>
  </div>
</template>

<script setup>
import { computed, inject, onBeforeUnmount, onMounted, provide } from 'vue'

const props = defineProps({
  label: { type: String, default: '' },
  prop: { type: String, default: '' },
  rules: { type: Array, default: undefined },
  required: { type: Boolean, default: false },
  labelWidth: { type: [String, Number], default: undefined }
})
const form = inject('uiForm', null)

const error = computed(() => (props.prop && form?.errors ? form.errors[props.prop] : ''))
const ruleList = computed(() => {
  const list = props.rules?.length ? props.rules : (props.prop ? form?.rules?.[props.prop] : []) || []
  return list
})
const isRequired = computed(
  () => props.required || ruleList.value.some((r) => r.required)
)
const labelStyle = computed(() => {
  const width = props.labelWidth ?? form?.labelWidth
  if (width === undefined || width === null || width === 'auto') return undefined
  return typeof width === 'number' ? `${width}px` : width
})

provide('uiFormItem', { prop: props.prop })
onMounted(() => {
  if (props.prop) {
    form?.registerField(props.prop, {
      get rules() {
        return ruleList.value
      }
    })
  }
})
onBeforeUnmount(() => {
  if (props.prop) form?.unregisterField(props.prop)
})
</script>
