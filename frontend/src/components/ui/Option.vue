<template>
  <span hidden></span>
</template>

<script setup>
import { inject, onBeforeUnmount, onMounted, reactive, watch } from 'vue'

const props = defineProps({
  label: { type: [String, Number], default: '' },
  value: { type: [String, Number, Boolean, Object], default: '' },
  disabled: { type: Boolean, default: false }
})
const select = inject('uiSelect', null)
const row = reactive({
  label: props.label === '' ? String(props.value ?? '') : String(props.label),
  value: props.value,
  disabled: props.disabled
})
watch(
  () => [props.label, props.value, props.disabled],
  () => {
    row.label = props.label === '' ? String(props.value ?? '') : String(props.label)
    row.value = props.value
    row.disabled = props.disabled
  }
)
onMounted(() => select?.addOption(row))
onBeforeUnmount(() => select?.removeOption(row))
</script>
