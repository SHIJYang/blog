<template>
  <Teleport to="body">
    <Transition name="ui-dialog-fade" @after-leave="$emit('closed')" @after-enter="$emit('opened')">
      <div
        v-if="modelValue"
        class="ui-dialog__mask"
        @mousedown.self="onMaskClick"
      >
        <div
          class="ui-dialog"
          :class="attrs.class"
          :style="{ width: dialogWidth }"
          role="dialog"
          aria-modal="true"
          :aria-label="title"
        >
          <header class="ui-dialog__header">
            <slot name="header">
              <h3 class="ui-dialog__title">{{ title }}</h3>
            </slot>
            <button
              v-if="showClose"
              type="button"
              class="ui-dialog__close"
              aria-label="关闭"
              @click="close"
            >
              <X :size="18" />
            </button>
          </header>
          <div class="ui-dialog__body">
            <slot />
          </div>
          <footer v-if="$slots.footer" class="ui-dialog__footer">
            <slot name="footer" />
          </footer>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<script setup>
import { computed, onBeforeUnmount, onMounted, useAttrs, watch } from 'vue'
import { X } from 'lucide-vue-next'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  modelValue: { type: Boolean, default: false },
  title: { type: String, default: '' },
  width: { type: [String, Number], default: '520px' },
  showClose: { type: Boolean, default: true },
  closeOnClickModal: { type: Boolean, default: true },
  appendToBody: { type: Boolean, default: true },
  destroyOnClose: { type: Boolean, default: false }
})
const emit = defineEmits(['update:modelValue', 'open', 'opened', 'close', 'closed'])
const attrs = useAttrs()

const dialogWidth = computed(() => (typeof props.width === 'number' ? `${props.width}px` : props.width))

function close() {
  emit('close')
  emit('update:modelValue', false)
}
function onMaskClick() {
  if (props.closeOnClickModal) close()
}
function onKeydown(event) {
  if (event.key === 'Escape' && props.modelValue) close()
}
watch(
  () => props.modelValue,
  (v) => {
    if (v) emit('open')
  }
)
onMounted(() => window.addEventListener('keydown', onKeydown))
onBeforeUnmount(() => window.removeEventListener('keydown', onKeydown))
</script>
