<template>
  <span hidden></span>
</template>

<script setup>
import { inject, onBeforeUnmount, onMounted, useSlots } from 'vue'

const props = defineProps({
  prop: { type: String, default: '' },
  label: { type: String, default: '' },
  width: { type: [String, Number], default: '' },
  minWidth: { type: [String, Number], default: '' },
  align: { type: String, default: 'left' },
  formatter: { type: Function, default: null },
  showOverflowTooltip: { type: Boolean, default: false },
  fixed: { type: String, default: '' },
  sortable: { type: [Boolean, String], default: false },
  className: { type: String, default: '' }
})
const table = inject('uiTable', null)
const slots = useSlots()
const descriptor = {
  get prop() { return props.prop },
  get label() { return props.label },
  get width() { return props.width },
  get minWidth() { return props.minWidth },
  get align() { return props.align },
  get formatter() { return props.formatter },
  get showOverflowTooltip() { return props.showOverflowTooltip },
  get className() { return props.className },
  get slot() { return slots.default || null },
  get headerSlot() { return slots.header || null },
  raw: props
}
onMounted(() => table?.addColumn(descriptor))
onBeforeUnmount(() => table?.removeColumn(descriptor))
</script>
