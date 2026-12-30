<template>
  <div class="ui-pagination">
    <span v-if="showTotal" class="ui-pagination__total">共 {{ total }} 条</span>
    <span v-if="showSizes" class="ui-pagination__sizes">
      <select :value="pageSize" @change="onSizeChange($event.target.value)">
        <option v-for="s in pageSizes" :key="s" :value="s">{{ s }} 条/页</option>
      </select>
    </span>
    <button
      type="button"
      class="ui-pagination__btn"
      :disabled="safePage <= 1"
      aria-label="上一页"
      @click="go(safePage - 1)"
    >
      ‹
    </button>
    <template v-for="(item, i) in pages" :key="`${item}-${i}`">
      <span v-if="item === '...'" class="ui-pagination__ellipsis">…</span>
      <button
        v-else
        type="button"
        class="ui-pagination__btn"
        :class="{ 'is-active': item === safePage }"
        @click="go(item)"
      >
        {{ item }}
      </button>
    </template>
    <button
      type="button"
      class="ui-pagination__btn"
      :disabled="safePage >= totalPages"
      aria-label="下一页"
      @click="go(safePage + 1)"
    >
      ›
    </button>
    <span v-if="showJumper" class="ui-pagination__jumper">
      前往
      <input
        type="number"
        :value="safePage"
        min="1"
        :max="totalPages"
        @keyup.enter="onJump"
      />
      页
    </span>
  </div>
</template>

<script setup>
import { computed } from 'vue'

const props = defineProps({
  currentPage: { type: Number, default: 1 },
  pageSize: { type: Number, default: 10 },
  pageSizes: { type: Array, default: () => [10, 20, 50, 100] },
  total: { type: Number, default: 0 },
  layout: { type: String, default: 'total, sizes, prev, pager, next, jumper' }
})
const emit = defineEmits([
  'update:currentPage',
  'update:current-page',
  'update:pageSize',
  'update:page-size',
  'current-change',
  'size-change'
])

const totalPages = computed(() => Math.max(1, Math.ceil((props.total || 0) / (props.pageSize || 10))))
const safePage = computed(() => Math.min(Math.max(1, props.currentPage || 1), totalPages.value))
const tokens = computed(() => props.layout.split(',').map((s) => s.trim()))
const showTotal = computed(() => tokens.value.includes('total'))
const showSizes = computed(() => tokens.value.includes('sizes'))
const showJumper = computed(() => tokens.value.includes('jumper'))

const pages = computed(() => {
  const total = totalPages.value
  const current = safePage.value
  if (total <= 7) return Array.from({ length: total }, (_, i) => i + 1)
  const list = []
  if (current <= 4) {
    list.push(1, 2, 3, 4, 5, '...', total)
  } else if (current >= total - 3) {
    list.push(1, '...', total - 4, total - 3, total - 2, total - 1, total)
  } else {
    list.push(1, '...', current - 1, current, current + 1, '...', total)
  }
  return list
})

function go(page) {
  const next = Math.min(Math.max(1, page), totalPages.value)
  if (next === safePage.value) return
  emit('update:currentPage', next)
  emit('update:current-page', next)
  emit('current-change', next)
}
function onSizeChange(raw) {
  const size = Number(raw)
  // 先同步页码，确保父组件在 size-change 中拉取数据时 current 已回到第一页
  emit('update:currentPage', 1)
  emit('update:current-page', 1)
  emit('update:pageSize', size)
  emit('update:page-size', size)
  emit('size-change', size)
}
function onJump(event) {
  const page = Number(event.target.value)
  if (Number.isFinite(page)) go(page)
}
</script>
