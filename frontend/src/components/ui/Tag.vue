<template>
  <span class="ui-tag" :class="classes"><slot /></span>
</template>

<script setup>
import { computed } from 'vue'

const props = defineProps({
  type: { type: String, default: '' },
  effect: { type: String, default: 'light' },
  size: { type: String, default: 'default' },
  round: { type: Boolean, default: false }
})

const classes = computed(() => ({
  [`ui-tag--${props.type}`]: !!props.type,
  'is-dark': props.effect === 'dark',
  'is-plain': props.effect === 'plain',
  'ui-tag--small': props.size === 'small',
  'ui-tag--large': props.size === 'large'
}))
</script>
