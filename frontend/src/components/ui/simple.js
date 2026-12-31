import { defineComponent, h, ref } from 'vue'
import { AlertTriangle, CheckCircle2, Info, Inbox, XCircle } from 'lucide-vue-next'

const slotOr = (slots, name, fallback = null) => slots[name]?.() ?? fallback

export const UiIcon = defineComponent({
  name: 'UiIcon',
  setup(_, { slots }) {
    return () => h('span', { class: 'ui-icon' }, slots.default?.())
  }
})

export const UiDivider = defineComponent({
  name: 'UiDivider',
  props: { direction: { type: String, default: 'horizontal' } },
  setup(props) {
    return () => h('span', { class: ['ui-divider', `ui-divider--${props.direction}`] })
  }
})

export const UiScrollbar = defineComponent({
  name: 'UiScrollbar',
  setup(_, { slots, attrs }) {
    return () =>
      h(
        'div',
        { ...attrs, class: ['ui-scrollbar', attrs.class] },
        slots.default?.()
      )
  }
})

export const UiContainer = defineComponent({
  name: 'UiContainer',
  setup(_, { slots, attrs }) {
    return () => h('div', { ...attrs, class: ['ui-container', attrs.class] }, slots.default?.())
  }
})

export const UiAside = defineComponent({
  name: 'UiAside',
  props: { width: { type: [String, Number], default: '' } },
  setup(props, { slots, attrs }) {
    return () =>
      h(
        'aside',
        { ...attrs, class: ['ui-aside', attrs.class], style: [{ width: typeof props.width === 'number' ? `${props.width}px` : props.width }, attrs.style] },
        slots.default?.()
      )
  }
})

export const UiHeader = defineComponent({
  name: 'UiHeader',
  props: { height: { type: [String, Number], default: '' } },
  setup(props, { slots, attrs }) {
    return () =>
      h(
        'header',
        { ...attrs, class: ['ui-header', attrs.class], style: [{ height: typeof props.height === 'number' ? `${props.height}px` : props.height }, attrs.style] },
        slots.default?.()
      )
  }
})

export const UiMain = defineComponent({
  name: 'UiMain',
  setup(_, { slots, attrs }) {
    return () => h('main', { ...attrs, class: ['ui-main', attrs.class] }, slots.default?.())
  }
})

export const UiRow = defineComponent({
  name: 'UiRow',
  props: { gutter: { type: [String, Number], default: 0 } },
  setup(props, { slots, attrs }) {
    const gap = Number(props.gutter) || 0
    return () =>
      h(
        'div',
        {
          ...attrs,
          class: ['ui-row', attrs.class],
          style: [{ display: 'flex', flexWrap: 'wrap', gap: `${gap}px`, alignItems: 'flex-start' }, attrs.style]
        },
        slots.default?.()
      )
  }
})

export const UiCol = defineComponent({
  name: 'UiCol',
  props: {
    span: { type: [String, Number], default: 24 },
    xs: { type: [String, Number], default: undefined },
    sm: { type: [String, Number], default: undefined },
    md: { type: [String, Number], default: undefined },
    lg: { type: [String, Number], default: undefined },
    xl: { type: [String, Number], default: undefined }
  },
  setup(props, { slots, attrs }) {
    const pct = (value) => `${(Number(value) / 24) * 100}%`
    return () => {
      const colVars = { '--ui-col-span': pct(props.span) }
      for (const key of ['xs', 'sm', 'md', 'lg', 'xl']) {
        if (props[key] !== undefined && props[key] !== null && props[key] !== '') {
          colVars[`--ui-col-${key}`] = pct(props[key])
        }
      }
      return h(
        'div',
        {
          ...attrs,
          class: ['ui-col', attrs.class],
          style: [colVars, attrs.style]
        },
        slots.default?.()
      )
    }
  }
})

export const UiTooltip = defineComponent({
  name: 'UiTooltip',
  props: {
    content: { type: String, default: '' },
    placement: { type: String, default: 'top' }
  },
  setup(props, { slots, attrs }) {
    return () =>
      h(
        'span',
        { ...attrs, class: ['ui-tooltip', attrs.class], 'data-tip': props.content },
        slots.default?.()
      )
  }
})

export const UiLink = defineComponent({
  name: 'UiLink',
  props: {
    type: { type: String, default: '' },
    underline: { type: String, default: 'hover' },
    href: { type: String, default: '' }
  },
  emits: ['click'],
  setup(props, { slots, attrs, emit }) {
    return () =>
      h(
        props.href ? 'a' : 'button',
        {
          ...attrs,
          type: props.href ? undefined : 'button',
          href: props.href || undefined,
          class: ['ui-link', props.type ? `ui-link--${props.type}` : '', attrs.class],
          onClick: (event) => emit('click', event)
        },
        slots.default?.()
      )
  }
})

export const UiImage = defineComponent({
  name: 'UiImage',
  props: {
    src: { type: String, default: '' },
    fit: { type: String, default: 'fill' },
    previewSrcList: { type: Array, default: () => [] },
    lazy: { type: Boolean, default: false }
  },
  setup(props, { attrs }) {
    function openPreview() {
      if (!props.previewSrcList?.length && !props.src) return
      const list = props.previewSrcList?.length ? props.previewSrcList : [props.src]
      document.querySelectorAll('[data-ui-preview]').forEach((el) => el.remove())
      const mask = document.createElement('div')
      mask.setAttribute('data-ui-preview', '1')
      Object.assign(mask.style, {
        position: 'fixed',
        inset: '0',
        zIndex: '6000',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'center',
        padding: '32px',
        background: 'rgba(20, 16, 10, .82)',
        cursor: 'zoom-out'
      })
      const img = document.createElement('img')
      img.src = list[0]
      Object.assign(img.style, {
        maxWidth: '92vw',
        maxHeight: '88vh',
        borderRadius: '12px',
        background: '#fffdf8'
      })
      mask.appendChild(img)
      mask.addEventListener('click', () => mask.remove())
      document.body.appendChild(mask)
    }
    return () =>
      h('img', {
        ...attrs,
        src: props.src,
        loading: props.lazy ? 'lazy' : undefined,
        style: [{ objectFit: props.fit }, attrs.style],
        onClick: (event) => {
          attrs.onClick?.(event)
          if (props.previewSrcList?.length) openPreview()
        }
      })
  }
})

export const UiEmpty = defineComponent({
  name: 'UiEmpty',
  props: {
    description: { type: String, default: '暂无数据' },
    imageSize: { type: [String, Number], default: 60 }
  },
  setup(props, { slots }) {
    return () =>
      h('div', { class: 'ui-empty' }, [
        h('div', { class: 'ui-empty__icon', style: { width: `${Math.max(48, Number(props.imageSize) * 0.8)}px`, height: `${Math.max(48, Number(props.imageSize) * 0.8)}px` } }, [h(Inbox, { size: 22 })]),
        props.description ? h('div', {}, props.description) : null,
        slots.default?.()
      ])
  }
})

export const UiAlert = defineComponent({
  name: 'UiAlert',
  props: {
    title: { type: String, default: '' },
    type: { type: String, default: 'info' },
    closable: { type: Boolean, default: true },
    showIcon: { type: Boolean, default: false }
  },
  setup(props, { slots }) {
    return () =>
      h('div', { class: ['ui-alert', `ui-alert--${props.type}`] }, [
        props.showIcon
          ? h('span', { class: 'ui-alert__icon' }, [
              h(
                props.type === 'error'
                  ? XCircle
                  : props.type === 'warning'
                    ? AlertTriangle
                    : props.type === 'success'
                      ? CheckCircle2
                      : Info,
                { size: 18 }
              )
            ])
          : null,
        h('div', { class: 'ui-alert__content' }, [
          props.title ? h('div', { class: 'ui-alert__title' }, props.title) : null,
          slots.default?.()
        ])
      ])
  }
})

export const UiSkeleton = defineComponent({
  name: 'UiSkeleton',
  props: { rows: { type: Number, default: 3 }, animated: { type: Boolean, default: true } },
  setup(props) {
    return () =>
      h(
        'div',
        { class: 'ui-skeleton' },
        Array.from({ length: Math.max(1, props.rows) }).map((_, i) =>
          h('div', {
            class: 'ui-skeleton__line',
            style: { width: i === props.rows - 1 ? '62%' : i % 2 ? '86%' : '100%' }
          })
        )
      )
  }
})

export const UiAvatar = defineComponent({
  name: 'UiAvatar',
  props: {
    src: { type: String, default: '' },
    size: { type: [String, Number], default: 36 }
  },
  setup(props, { slots }) {
    const px = typeof props.size === 'number' ? props.size : Number(props.size) || 36
    return () =>
      h(
        'span',
        {
          class: 'ui-avatar',
          style: { width: `${px}px`, height: `${px}px`, fontSize: `${Math.max(11, px * 0.4)}px` }
        },
        props.src ? h('img', { src: props.src, alt: '' }) : slots.default?.()
      )
  }
})

export const UiCard = defineComponent({
  name: 'UiCard',
  props: { shadow: { type: String, default: 'never' } },
  setup(_, { slots, attrs }) {
    return () =>
      h('section', { ...attrs, class: ['ui-card', attrs.class] }, [
        slots.header ? h('header', { class: 'ui-card__header' }, slots.header()) : null,
        h('div', { class: 'ui-card__body' }, slots.default?.())
      ])
  }
})
