<template>
  <div
    class="ui-input"
    :class="[attrs.class, { 'is-focus': focused, 'is-disabled': disabled }]"
    :style="attrs.style"
  >
    <slot name="prepend" />
    <component :is="prefixIcon" v-if="prefixIcon" class="ui-input__prefix" :size="18" />
    <textarea
      v-if="isTextarea"
      v-bind="inputAttrs"
      class="ui-input__inner"
      :value="modelValue"
      :placeholder="placeholder"
      :disabled="disabled"
      :rows="rows"
      :maxlength="maxlength"
      @input="onInput"
      @focus="onFocus"
      @blur="onBlur"
    ></textarea>
    <input
      v-else
      v-bind="inputAttrs"
      class="ui-input__inner"
      :type="inputType"
      :value="modelValue"
      :placeholder="placeholder"
      :disabled="disabled"
      :maxlength="maxlength"
      @input="onInput"
      @focus="onFocus"
      @blur="onBlur"
    />
    <span v-if="showWordLimit && countMax > 0" class="ui-input__count">{{ wordCount }}/{{ countMax }}</span>
    <button
      v-if="clearable && hasValue && !disabled"
      type="button"
      class="ui-input__icon-btn"
      aria-label="清空"
      @click="clear"
    >
      <X :size="18" />
    </button>
    <button
      v-if="type === 'password' && showPassword"
      type="button"
      class="ui-input__icon-btn"
      :aria-label="showPwd ? '隐藏密码' : '显示密码'"
      @click="showPwd = !showPwd"
    >
      <EyeOff v-if="showPwd" :size="18" />
      <Eye v-else :size="18" />
    </button>
    <slot name="suffix" />
    <span v-if="$slots.append" class="ui-input__append"><slot name="append" /></span>
  </div>
</template>

<script setup>
import { computed, ref, useAttrs } from 'vue'
import { Eye, EyeOff, X } from 'lucide-vue-next'

defineOptions({ inheritAttrs: false })

const props = defineProps({
  modelValue: { type: [String, Number], default: '' },
  type: { type: String, default: 'text' },
  placeholder: { type: String, default: '' },
  disabled: { type: Boolean, default: false },
  clearable: { type: Boolean, default: false },
  showPassword: { type: Boolean, default: false },
  showWordLimit: { type: Boolean, default: false },
  prefixIcon: { type: [Object, Function], default: null },
  maxlength: { type: [String, Number], default: undefined },
  rows: { type: [String, Number], default: 3 }
})
const emit = defineEmits(['update:modelValue', 'clear', 'focus', 'blur'])
const attrs = useAttrs()
const focused = ref(false)
const showPwd = ref(false)

const isTextarea = computed(() => props.type === 'textarea')
const inputType = computed(() => (props.type === 'password' && showPwd.value ? 'text' : props.type))
const hasValue = computed(() => props.modelValue !== '' && props.modelValue !== null && props.modelValue !== undefined)
const countMax = computed(() => Number(props.maxlength) || 0)
const wordCount = computed(() => Array.from(String(props.modelValue ?? '')).length)

const splitAttrs = computed(() => {
  const { class: cls, style, ...rest } = attrs
  return { cls, style, rest }
})
const inputAttrs = computed(() => {
  const { onInput, onFocus, onBlur, ...rest } = splitAttrs.value.rest
  return rest
})

function onInput(event) {
  emit('update:modelValue', event.target.value)
  // keyup/etc 通过 $attrs 绑定到内部 input；这里补发 input 事件由 fallthrough 处理
  attrs.onInput?.(event)
}

function onFocus(event) {
  focused.value = true
  emit('focus', event)
  attrs.onFocus?.(event)
}

function onBlur(event) {
  focused.value = false
  emit('blur', event)
  attrs.onBlur?.(event)
}

function clear() {
  emit('update:modelValue', '')
  emit('clear')
}
</script>
