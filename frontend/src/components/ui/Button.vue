<template>
  <button
    :type="nativeType"
    class="ui-btn"
    :class="classes"
    :disabled="disabled || loading"
    @click="$emit('click', $event)"
  >
    <span v-if="loading" class="ui-btn__spinner" aria-hidden="true"></span>
    <component :is="icon" v-else-if="icon" class="ui-btn__icon" :size="18" :stroke-width="2" />
    <slot />
  </button>
</template>

<script setup>
import { computed } from 'vue'

const props = defineProps({
  type: { type: String, default: '' },
  size: { type: String, default: 'default' },
  plain: { type: Boolean, default: false },
  link: { type: Boolean, default: false },
  text: { type: Boolean, default: false },
  round: { type: Boolean, default: false },
  circle: { type: Boolean, default: false },
  loading: { type: Boolean, default: false },
  disabled: { type: Boolean, default: false },
  icon: { type: [Object, Function], default: null },
  nativeType: { type: String, default: 'button' }
})
defineEmits(['click'])

const classes = computed(() => ({
  [`ui-btn--${props.type}`]: ['primary', 'danger', 'success', 'warning', 'info'].includes(props.type),
  'is-plain': props.plain,
  'is-link': props.link,
  'is-text': props.text,
  'is-round': props.round,
  'is-circle': props.circle,
  'ui-btn--small': props.size === 'small',
  'ui-btn--large': props.size === 'large',
  'is-disabled': props.disabled || props.loading
}))
</script>
