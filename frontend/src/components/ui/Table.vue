<template>
  <div
    class="ui-table-wrap"
    :class="[attrs.class, { 'is-borderless': !border }]"
    :style="attrs.style"
  >
    <div class="ui-table__hidden-cols"><slot /></div>
    <table class="ui-table">
      <thead>
        <tr>
          <th
            v-for="col in columns"
            :key="col.key"
            :class="col.align === 'right' ? 'is-right' : ''"
            :style="colStyle(col)"
          >
            <HeaderCell :column="col" />
          </th>
        </tr>
      </thead>
      <tbody>
        <tr v-if="!data || data.length === 0">
          <td class="ui-table__empty" :colspan="Math.max(1, columns.length)">
            <slot v-if="$slots.empty" name="empty" />
            <template v-else>{{ emptyText }}</template>
          </td>
        </tr>
        <tr v-for="(row, rowIndex) in data || []" :key="row?.id ?? rowIndex">
          <td
            v-for="col in columns"
            :key="col.key"
            :style="colStyle(col)"
            :class="[col.className, col.align === 'right' ? 'is-right' : '']"
          >
            <div
              :class="{ 'ui-table__cell-ellipsis': col.showOverflowTooltip }"
              :title="col.showOverflowTooltip && col.prop ? String(row?.[col.prop] ?? '') : undefined"
            >
              <Cell :column="col" :row="row" :index="rowIndex" />
            </div>
          </td>
        </tr>
      </tbody>
    </table>
  </div>
</template>

<script setup>
import { defineComponent, h, onBeforeUnmount, provide, reactive, useAttrs } from 'vue'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  data: { type: Array, default: () => [] },
  border: { type: Boolean, default: false },
  size: { type: String, default: 'default' },
  emptyText: { type: String, default: '暂无数据' }
})
const attrs = useAttrs()
const columns = reactive([])
let seq = 0

function addColumn(desc) {
  if (desc.__key) return
  Object.defineProperty(desc, '__key', { value: ++seq, enumerable: false })
  columns.push(desc)
}
function removeColumn(desc) {
  const idx = columns.indexOf(desc)
  if (idx >= 0) columns.splice(idx, 1)
}
provide('uiTable', { addColumn, removeColumn })

function colStyle(col) {
  const style = { textAlign: col.align || 'left' }
  if (col.width) {
    style.width = typeof col.width === 'number' ? `${col.width}px` : col.width
  }
  if (col.minWidth) {
    style.minWidth = typeof col.minWidth === 'number' ? `${col.minWidth}px` : col.minWidth
  }
  return style
}

const HeaderCell = defineComponent({
  name: 'UiTableHeaderCell',
  props: {
    column: { type: Object, required: true }
  },
  setup(cellProps) {
    return () => {
      const col = cellProps.column
      if (col.headerSlot) return col.headerSlot()
      return col.label
    }
  }
})

const Cell = defineComponent({
  name: 'UiTableCell',
  props: {
    column: { type: Object, required: true },
    row: { type: Object, default: () => ({}) },
    index: { type: Number, default: 0 }
  },
  setup(cellProps) {
    return () => {
      const col = cellProps.column
      if (col.slot) {
        return col.slot({ row: cellProps.row, column: col.raw, $index: cellProps.index })
      }
      const value = col.prop ? cellProps.row?.[col.prop] : ''
      if (typeof col.formatter === 'function') {
        const formatted = col.formatter(cellProps.row, col.raw, value, cellProps.index)
        if (formatted !== undefined && formatted !== null) return formatted
      }
      return value ?? ''
    }
  }
})
</script>
