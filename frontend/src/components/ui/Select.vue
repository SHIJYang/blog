<template>
  <div
    ref="rootRef"
    class="ui-select"
    :class="[attrs.class, { 'is-open': open, 'is-disabled': disabled }]"
    :style="attrs.style"
    @click="toggle"
  >
    <div class="ui-select__value">
      <template v-if="multiple">
        <span v-for="val in selectedArray" :key="String(val)" class="ui-select__tag">
          {{ labelOf(val) }}
          <i v-if="!disabled" @click.stop="removeValue(val)"><X :size="12" /></i>
        </span>
        <input
          v-if="filterable && !disabled && open"
          ref="filterInputRef"
          v-model="query"
          class="ui-select__filter"
          :placeholder="selectedArray.length ? '' : placeholder"
          @click.stop
          @keydown="onFilterKeydown"
        />
        <span v-else-if="!selectedArray.length" class="ui-select__placeholder">{{ placeholder }}</span>
      </template>
      <template v-else>
        <input
          v-if="filterable && !disabled && open"
          ref="filterInputRef"
          v-model="query"
          class="ui-select__filter"
          :placeholder="hasSingleValue ? labelOf(modelValue) : placeholder"
          @click.stop
          @keydown="onFilterKeydown"
        />
        <span v-else-if="hasSingleValue" class="ui-select__single">{{ labelOf(modelValue) }}</span>
        <span v-else class="ui-select__placeholder">{{ placeholder }}</span>
      </template>
    </div>
    <button
      v-if="clearable && hasValue && !disabled"
      type="button"
      class="ui-select__clear"
      aria-label="清空"
      @click.stop="clearValue"
    >
      <X :size="14" />
    </button>
    <span class="ui-select__arrow" aria-hidden="true"><ChevronDown :size="18" /></span>
    <div style="display: none"><slot /></div>
    <Teleport to="body">
      <div
        v-if="open"
        ref="menuRef"
        class="ui-select__menu"
        :style="menuStyle"
        @mousedown.stop
      >
        <template v-if="filteredOptions.length || showCreate">
          <div
            v-if="showCreate"
            class="ui-select__option"
            @click="choose(query.trim())"
          >
            <span>创建「{{ query.trim() }}」</span>
          </div>
          <div
            v-for="opt in filteredOptions"
            :key="String(opt.value)"
            class="ui-select__option"
            :class="{ 'is-selected': isSelected(opt.value), 'is-disabled': opt.disabled }"
            @click="opt.disabled ? null : choose(opt.value)"
          >
            <span>{{ opt.label }}</span>
            <Check v-if="isSelected(opt.value)" :size="16" />
          </div>
        </template>
        <div v-else class="ui-select__empty">{{ loading ? '加载中…' : '暂无选项' }}</div>
      </div>
    </Teleport>
  </div>
</template>

<script setup>
import { computed, nextTick, onBeforeUnmount, onMounted, provide, reactive, ref, useAttrs, watch } from 'vue'
import { Check, ChevronDown, X } from 'lucide-vue-next'

defineOptions({ inheritAttrs: false })

const props = defineProps({
  modelValue: { type: [String, Number, Boolean, Array, Object, null], default: undefined },
  placeholder: { type: String, default: '请选择' },
  multiple: { type: Boolean, default: false },
  filterable: { type: Boolean, default: false },
  allowCreate: { type: Boolean, default: false },
  defaultFirstOption: { type: Boolean, default: false },
  clearable: { type: Boolean, default: false },
  disabled: { type: Boolean, default: false },
  loading: { type: Boolean, default: false }
})
const emit = defineEmits(['update:modelValue', 'change', 'clear'])
const attrs = useAttrs()

const triggerRef = ref(null)
const rootRef = ref(null)
const filterInputRef = ref(null)
const menuRef = ref(null)
const open = ref(false)
const query = ref('')
const menuStyle = ref({ left: '0px', top: '0px', width: '200px' })
const options = reactive([])

function addOption(row) {
  if (!options.includes(row)) options.push(row)
}
function removeOption(row) {
  const idx = options.indexOf(row)
  if (idx >= 0) options.splice(idx, 1)
}
provide('uiSelect', { addOption, removeOption })

const selectedArray = computed(() => (Array.isArray(props.modelValue) ? props.modelValue : []))
const hasSingleValue = computed(() => props.modelValue !== undefined && props.modelValue !== null && props.modelValue !== '')
const hasValue = computed(() => (props.multiple ? selectedArray.value.length > 0 : hasSingleValue.value))

function labelOf(value) {
  const hit = options.find((o) => o.value === value)
  return hit ? hit.label : String(value ?? '')
}
function isSelected(value) {
  return props.multiple ? selectedArray.value.some((v) => v === value) : props.modelValue === value
}
const filteredOptions = computed(() => {
  if (!props.filterable || !query.value.trim()) return options
  const kw = query.value.trim().toLowerCase()
  return options.filter((o) => String(o.label).toLowerCase().includes(kw))
})
const showCreate = computed(() => {
  if (!props.allowCreate || !query.value.trim()) return false
  const q = query.value.trim()
  return !options.some((o) => String(o.label) === q || String(o.value) === q) &&
    !selectedArray.value.includes(q)
})

function positionMenu() {
  const el = rootRef.value
  if (!el) return
  const rect = el.getBoundingClientRect()
  const spaceBelow = window.innerHeight - rect.bottom
  const maxHeight = Math.min(240, Math.max(120, (spaceBelow > 160 ? spaceBelow : rect.top) - 12))
  menuStyle.value = {
    left: `${rect.left}px`,
    top: spaceBelow > 160 ? `${rect.bottom + 4}px` : `${Math.max(8, rect.top - maxHeight - 4)}px`,
    width: `${Math.max(rect.width, 140)}px`,
    maxHeight: `${maxHeight}px`
  }
}
function openMenu() {
  if (props.disabled) return
  open.value = true
  nextTick(() => {
    positionMenu()
    if (props.filterable) filterInputRef.value?.focus()
  })
}
function closeMenu() {
  open.value = false
  query.value = ''
}
function toggle() {
  if (props.disabled) return
  if (open.value && !props.multiple) closeMenu()
  else if (open.value) closeMenu()
  else openMenu()
}
function choose(value) {
  if (props.multiple) {
    const next = isSelected(value)
      ? selectedArray.value.filter((v) => v !== value)
      : [...selectedArray.value, value]
    emit('update:modelValue', next)
    emit('change', next)
    query.value = ''
    if (next.length) nextTick(positionMenu)
  } else {
    emit('update:modelValue', value)
    emit('change', value)
    closeMenu()
  }
}
function removeValue(value) {
  const next = selectedArray.value.filter((v) => v !== value)
  emit('update:modelValue', next)
  emit('change', next)
}
function clearValue() {
  const next = props.multiple ? [] : ''
  emit('update:modelValue', next)
  emit('change', next)
  emit('clear')
  closeMenu()
}
function onFilterKeydown(event) {
  if (event.key === 'Enter') {
    event.preventDefault()
    if (props.allowCreate && query.value.trim()) {
      choose(query.value.trim())
    } else if (props.defaultFirstOption && filteredOptions.value.length) {
      choose(filteredOptions.value[0].value)
    }
  } else if (event.key === 'Escape') {
    closeMenu()
  } else if (event.key === 'Backspace' && !query.value && selectedArray.value.length) {
    removeValue(selectedArray.value[selectedArray.value.length - 1])
  }
}
function onDocClick(event) {
  if (!open.value) return
  if (rootRef.value?.contains(event.target) || menuRef.value?.contains(event.target)) return
  closeMenu()
}
function onViewportChange() {
  if (open.value) positionMenu()
}
watch(
  () => props.modelValue,
  () => {
    if (open.value) nextTick(positionMenu)
  }
)
watch(
  () => props.disabled,
  (v) => {
    if (v) closeMenu()
  }
)
onMounted(() => {
  document.addEventListener('click', onDocClick, true)
  window.addEventListener('resize', onViewportChange)
  window.addEventListener('scroll', onViewportChange, true)
})
onBeforeUnmount(() => {
  document.removeEventListener('click', onDocClick, true)
  window.removeEventListener('resize', onViewportChange)
  window.removeEventListener('scroll', onViewportChange, true)
})
</script>
