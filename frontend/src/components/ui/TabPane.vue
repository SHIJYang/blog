<template>
  <div v-show="isActive" class="ui-tab-pane" role="tabpanel">
    <slot />
  </div>
</template>

<script setup>
import { computed, inject, onBeforeUnmount, onMounted } from 'vue'

const props = defineProps({
  label: { type: String, default: '' },
  name: { type: String, default: '' }
})
const tabs = inject('uiTabs', null)
const pane = {
  get name() { return props.name },
  get label() { return props.label }
}
const isActive = computed(() => tabs?.active === props.name)
onMounted(() => tabs?.addPane(pane))
onBeforeUnmount(() => tabs?.removePane(pane))
</script>
