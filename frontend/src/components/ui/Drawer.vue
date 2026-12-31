<template>
  <Teleport to="body">
    <Transition name="ui-drawer-fade">
      <div v-if="modelValue" class="ui-drawer__mask" @mousedown.self="close">
        <aside
          class="ui-drawer"
          :style="{ width: drawerWidth }"
          role="dialog"
          aria-modal="true"
          :aria-label="title"
        >
          <header class="ui-drawer__header">
            <h3 class="ui-dialog__title">{{ title }}</h3>
            <button type="button" class="ui-dialog__close" aria-label="关闭" @click="close">
              <X :size="18" />
            </button>
          </header>
          <div class="ui-drawer__body">
            <slot />
          </div>
        </aside>
      </div>
    </Transition>
  </Teleport>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted } from 'vue'
import { X } from 'lucide-vue-next'

const props = defineProps({
  modelValue: { type: Boolean, default: false },
  title: { type: String, default: '' },
  size: { type: [String, Number], default: '420px' }
})
const emit = defineEmits(['update:modelValue', 'closed', 'open'])
const drawerWidth = computed(() => {
  if (typeof props.size === 'number') return `${props.size}px`
  const raw = String(props.size || '420px')
  return /^\d+$/.test(raw) ? `${raw}px` : raw
})
function close() {
  emit('update:modelValue', false)
}
function onKeydown(event) {
  if (event.key === 'Escape' && props.modelValue) close()
}
onMounted(() => window.addEventListener('keydown', onKeydown))
onBeforeUnmount(() => window.removeEventListener('keydown', onKeydown))
</script>
