<template>
  <div class="ui-tabs" :class="attrs.class">
    <div class="ui-tabs__nav" role="tablist">
      <button
        v-for="pane in panes"
        :key="pane.name"
        type="button"
        class="ui-tabs__tab"
        :class="{ 'is-active': pane.name === modelValue }"
        role="tab"
        :aria-selected="pane.name === modelValue"
        @click="select(pane.name)"
      >
        {{ pane.label }}
      </button>
    </div>
    <div class="ui-tabs__content"><slot /></div>
  </div>
</template>

<script setup>
import { provide, reactive, useAttrs } from 'vue'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  modelValue: { type: [String, Number], default: '' },
  type: { type: String, default: '' }
})
const emit = defineEmits(['update:modelValue', 'tab-change', 'tab-click'])
const attrs = useAttrs()
const panes = reactive([])
let seq = 0

function addPane(pane) {
  if (pane.__key) return
  Object.defineProperty(pane, '__key', { value: ++seq, enumerable: false })
  panes.push(pane)
}
function removePane(pane) {
  const idx = panes.indexOf(pane)
  if (idx >= 0) panes.splice(idx, 1)
}
function select(name) {
  if (name === props.modelValue) return
  emit('update:modelValue', name)
  emit('tab-change', name)
  emit('tab-click', name)
}
provide('uiTabs', {
  get active() { return props.modelValue },
  addPane,
  removePane
})
</script>
