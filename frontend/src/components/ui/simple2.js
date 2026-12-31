import { defineComponent, h, inject, onBeforeUnmount, onMounted, provide, ref, watch } from 'vue'
import { useRouter } from 'vue-router'
import { ChevronDown, ChevronRight } from 'lucide-vue-next'

export const UiCollapseItem = defineComponent({
  name: 'UiCollapseItem',
  props: { title: { type: String, default: '' }, name: { type: String, default: '' } },
  setup(props, { slots }) {
    const open = ref(false)
    return () =>
      h('div', { class: 'ui-collapse-item' }, [
        h(
          'button',
          { type: 'button', class: 'ui-collapse-item__head', 'aria-expanded': open.value, onClick: () => (open.value = !open.value) },
          [h('span', {}, props.title), h(open.value ? ChevronDown : ChevronRight, { size: 18 })]
        ),
        open.value ? h('div', { class: 'ui-collapse-item__body' }, slots.default?.()) : null
      ])
  }
})

export const UiCollapse = defineComponent({
  name: 'UiCollapse',
  props: { modelValue: { type: [Array, String], default: () => [] }, accordion: { type: Boolean, default: false } },
  setup(_, { slots, attrs }) {
    return () => h('div', { ...attrs, class: ['ui-collapse', attrs.class] }, slots.default?.())
  }
})

export const UiTimelineItem = defineComponent({
  name: 'UiTimelineItem',
  props: { timestamp: { type: String, default: '' }, type: { type: String, default: '' } },
  setup(props, { slots }) {
    return () =>
      h('div', { class: 'ui-timeline-item' }, [
        h('span', { class: 'ui-timeline-item__dot' }),
        h('div', { class: 'ui-timeline-item__body' }, [
          props.timestamp ? h('div', { class: 'ui-timeline-item__time' }, props.timestamp) : null,
          slots.default?.()
        ])
      ])
  }
})

export const UiTimeline = defineComponent({
  name: 'UiTimeline',
  setup(_, { slots, attrs }) {
    return () => h('div', { ...attrs, class: ['ui-timeline', attrs.class] }, slots.default?.())
  }
})

export const UiUpload = defineComponent({
  name: 'UiUpload',
  props: {
    accept: { type: String, default: '' },
    disabled: { type: Boolean, default: false },
    beforeUpload: { type: Function, default: null },
    httpRequest: { type: Function, default: null },
    autoUpload: { type: Boolean, default: true },
    showFileList: { type: Boolean, default: true },
    drag: { type: Boolean, default: false },
    limit: { type: Number, default: 0 }
  },
  emits: ['change'],
  setup(props, { slots, attrs, emit }) {
    const inputRef = ref(null)
    const pick = () => {
      if (!props.disabled) inputRef.value?.click()
    }
    const onChange = async (event) => {
      const file = event.target.files?.[0]
      event.target.value = ''
      if (!file) return
      emit('change', file)
      if (props.httpRequest) {
        try {
          await props.httpRequest({ file })
        } catch (error) {
          console.error('[ui-upload] httpRequest failed', error)
        }
        return
      }
      if (props.beforeUpload) {
        try {
          const result = await props.beforeUpload(file)
          if (result === false) return
        } catch (error) {
          console.error('[ui-upload] beforeUpload failed', error)
          return
        }
      }
    }
    return () =>
      h('span', { ...attrs, class: ['ui-upload', attrs.class], onClick: pick }, [
        slots.default?.(),
        h('input', {
          ref: inputRef,
          type: 'file',
          accept: props.accept,
          disabled: props.disabled,
          onChange
        })
      ])
  }
})

export const UiDropdownItem = defineComponent({
  name: 'UiDropdownItem',
  props: {
    command: { type: [String, Number, Object], default: '' },
    disabled: { type: Boolean, default: false },
    divided: { type: Boolean, default: false }
  },
  setup(props, { slots, attrs }) {
    const dropdown = inject('uiDropdown', null)
    return () =>
      h(
        'div',
        {
          ...attrs,
          class: ['ui-dropdown-item', { 'is-disabled': props.disabled, 'is-divided': props.divided }, attrs.class],
          onClick: (event) => {
            if (props.disabled) return
            // Dropdown 外层通过事件代理读取 command 属性
            event.stopPropagation()
            dropdown?.select?.(props.command)
          }
        },
        slots.default?.()
      )
  }
})

export const UiDropdownMenu = defineComponent({
  name: 'UiDropdownMenu',
  setup(_, { slots, attrs }) {
    return () => h('div', { class: 'ui-dropdown__menu' }, slots.default?.())
  }
})

export const UiDropdown = defineComponent({
  name: 'UiDropdown',
  props: { trigger: { type: String, default: 'hover' } },
  emits: ['command'],
  setup(props, { slots, attrs, emit }) {
    const open = ref(false)
    let stopTimer = null
    const show = () => {
      clearTimeout(stopTimer)
      open.value = true
    }
    const hide = () => {
      if (props.trigger === 'click') return
      stopTimer = setTimeout(() => (open.value = false), 120)
    }
    const onDocClick = (event) => {
      if (!root.value?.contains(event.target)) open.value = false
    }
    const root = ref(null)
    onMounted(() => document.addEventListener('click', onDocClick, true))
    onBeforeUnmount(() => {
      document.removeEventListener('click', onDocClick, true)
      clearTimeout(stopTimer)
    })
    provide('uiDropdown', {
      select(command) {
        emit('command', command)
        open.value = false
      }
    })
    return () =>
      h(
        'div',
        {
          ...attrs,
          ref: root,
          class: ['ui-dropdown', attrs.class],
          onMouseenter: props.trigger === 'hover' ? show : undefined,
          onMouseleave: props.trigger === 'hover' ? hide : undefined,
          onClick: props.trigger === 'click' ? () => (open.value = !open.value) : undefined
        },
        [
          h('span', { class: 'ui-dropdown__trigger' }, slots.default?.()),
          open.value ? h('div', { class: 'ui-dropdown__menu-wrap', onClick: (e) => e.stopPropagation() }, slots.dropdown?.()) : null
        ]
      )
  }
})

export const UiMenu = defineComponent({
  name: 'UiMenu',
  props: {
    defaultActive: { type: String, default: '' },
    router: { type: Boolean, default: false },
    collapse: { type: Boolean, default: false },
    mode: { type: String, default: 'vertical' }
  },
  setup(props, { slots, attrs }) {
    const active = ref(props.defaultActive)
    watch(() => props.defaultActive, (v) => { active.value = v })
    const router = useRouterSafe()
    provide('uiMenu', {
      get active() { return active.value },
      get collapse() { return props.collapse },
      select(index) {
        active.value = index
        if (props.router && router && index?.startsWith('/')) router.push(index)
      }
    })
    return () =>
      h(
        'nav',
        { ...attrs, class: ['ui-menu', attrs.class, { 'is-collapsed': props.collapse }] },
        slots.default?.()
      )
  }
})

function useRouterSafe() {
  try {
    return useRouter()
  } catch {
    return null
  }
}

export const UiMenuItem = defineComponent({
  name: 'UiMenuItem',
  props: { index: { type: String, default: '' } },
  setup(props, { slots, attrs }) {
    const menu = inject('uiMenu', null)
    return () =>
      h(
        'div',
        {
          ...attrs,
          class: ['ui-menu-item', { 'is-active': menu?.active === props.index }, attrs.class],
          title: menu?.collapse ? ' ' : undefined,
          onClick: () => menu?.select(props.index)
        },
        [
          h('span', { class: 'ui-menu-item__icon' }, slots.default?.()),
          h('span', { class: 'ui-menu-item__title' }, slots.title?.())
        ]
      )
  }
})
