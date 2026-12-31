<template>
  <div class="memory-list-panel">
    <div class="panel-head">
      <h2 class="panel-title">小念记得</h2>
      <span v-if="memories.length" class="panel-count">{{ memories.length }}</span>
    </div>

    <!-- 搜索记忆 -->
    <div class="search-box">
      <Search :size="18" class="search-box__icon" aria-hidden="true" />
      <UiInput
        v-model="keyword"
        class="search-box__input"
        type="search"
        placeholder="搜索记忆"
        aria-label="搜索记忆"
        clearable
        @keyup.enter="doSearch"
        @clear="clearSearch"
      />
    </div>

    <!-- 记忆列表 -->
    <div v-if="memories.length" class="memory-list">
      <div
        v-for="m in memories"
        :key="m.id"
        class="memory-item"
        :class="{ active: m.id === activeId }"
        role="button"
        tabindex="0"
        :aria-pressed="m.id === activeId"
        @click="emit('select', m)"
        @keydown.enter="emit('select', m)"
        @keydown.space.prevent="emit('select', m)"
      >
        <img
          v-if="m.coverThumb || m.coverPhoto"
          :src="m.coverThumb || m.coverPhoto"
          class="memory-thumb"
          alt=""
          loading="lazy"
        />
        <div v-else class="memory-thumb memory-thumb--empty" aria-hidden="true"></div>

        <div class="memory-meta">
          <span class="memory-title">{{ m.autoTitle || '未命名' }}</span>
          <span class="memory-sub">
            <span class="memory-status">{{ statusLabel(m.status) }}</span>
            <span v-if="firstEmotion(m)" class="memory-emotion">{{ firstEmotion(m) }}</span>
            <span v-if="m.publishedArticleId" class="memory-published">已发布</span>
          </span>
        </div>

        <div class="memory-actions" @click.stop>
          <UiButton text size="small" @click="emit('edit', m)">编辑</UiButton>
          <UiButton
            v-if="m.status === 2 || m.status === 3"
            text
            size="small"
            @click="emit('condense', m)"
          >
            凝聚
          </UiButton>
          <UiButton
            v-if="m.status === 3 && !m.publishedArticleId"
            text
            size="small"
            @click="emit('publish', m)"
          >
            发布
          </UiButton>
          <UiButton text size="small" @click="emit('privacy', m)">隐私</UiButton>
          <UiverseDeleteButton label="废弃" @click="emit('abandon', m)" />
        </div>

        <!-- 记忆闪光点（点击可展开/收起，可手动添加/删除） -->
        <div v-if="m.status === 3" class="memory-insights" @click.stop>
          <UiButton link size="small" @click="toggleInsights(m)">
            {{ m._expanded ? '收起闪光点' : '闪光点' }}
          </UiButton>
          <template v-if="m._expanded">
            <div v-if="m._insights && m._insights.length" class="insight-list">
              <div v-for="ins in m._insights" :key="ins.id" class="insight-item">
                <span v-if="ins.emotion" class="insight-emotion">{{ ins.emotion }}</span>
                <span class="insight-text">{{ ins.content }}</span>
                <UiButton
                  text
                  size="small"
                  class="insight-del"
                  aria-label="删除闪光点"
                  @click="removeInsight(m, ins)"
                >
                  <X :size="18" />
                </UiButton>
              </div>
            </div>
            <p v-else class="insight-empty">还没有闪光点，AI 凝聚时自动提炼，也可以自己添加。</p>
            <div class="insight-add">
              <UiInput
                v-model="m._newInsight"
                class="insight-input"
                placeholder="记一个闪光点"
                :maxlength="200"
                aria-label="新的闪光点"
                @keyup.enter="addInsight(m)"
              />
              <UiButton type="primary" size="small" :loading="m._adding" @click="addInsight(m)">
                添加
              </UiButton>
            </div>
          </template>
        </div>
      </div>
    </div>

    <!-- 无记忆 -->
    <div v-else class="memory-empty">
      <p class="empty-title">还没有记忆</p>
      <p class="empty-tip">上传一张照片，小念会陪你聊聊那一刻，再把对话凝聚成一段日记。</p>
      <div class="empty-guide">
        <p><span>1</span>上传照片，创建一条新记忆</p>
        <p><span>2</span>在右侧和小念聊聊当时的感受</p>
        <p><span>3</span>聊完后点击「凝聚」，整理成成念</p>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, watch } from 'vue'
import { UiMessage } from '@/components/ui/feedback'
import { Search, X } from 'lucide-vue-next'
import {
  getMemoryList,
  searchMemory,
  getMemoryPublishStatus,
  getMemoryInsights,
  addMemoryInsight,
  deleteMemoryInsight
} from '@/api/memory'
import UiverseDeleteButton from '@/components/uiverse/UiverseDeleteButton.vue'

export type MemItem = {
  id: number
  coverPhoto?: string
  coverThumb?: string
  autoTitle?: string
  status?: number
  emotions?: string
  privacy?: number
  publishedArticleId?: number | null
  _expanded?: boolean
  _insights?: any[]
  _newInsight?: string
  _adding?: boolean
}

const props = withDefaults(defineProps<{
  /** 当前选中的记忆 id（高亮用） */
  activeId?: number | null
  /** 外部刷新信号（值变化即重新加载列表） */
  refreshTick?: number
}>(), { activeId: null, refreshTick: 0 })

const emit = defineEmits<{
  (e: 'select', item: MemItem): void
  (e: 'edit', item: MemItem): void
  (e: 'condense', item: MemItem): void
  (e: 'publish', item: MemItem): void
  (e: 'privacy', item: MemItem): void
  (e: 'abandon', item: MemItem): void
}>()

const memories = ref<MemItem[]>([])
const keyword = ref('')

function firstEmotion(m: MemItem) {
  return m.emotions ? String(m.emotions).split(',')[0].trim() : ''
}

async function fillPublishStatus(list: MemItem[]) {
  for (const m of list) {
    if (m.status === 3) {
      try { m.publishedArticleId = await getMemoryPublishStatus(m.id) } catch { m.publishedArticleId = null }
    } else {
      m.publishedArticleId = null
    }
  }
}

// 加载列表（含发布状态补齐）
async function loadList() {
  try {
    const res = await getMemoryList({ current: 1, size: 50, status: null, order: 'create_desc' })
    memories.value = res?.records || []
    await fillPublishStatus(memories.value)
  } catch (e) { /* 静默 */ }
}

// 搜索
async function doSearch() {
  const kw = keyword.value.trim()
  try {
    if (kw) {
      const res = await searchMemory({ keyword: kw, current: 1, size: 50 })
      memories.value = res?.records || []
      await fillPublishStatus(memories.value)
    } else {
      loadList()
    }
  } catch (e) {
    UiMessage.error('搜索失败')
  }
}

function clearSearch() {
  keyword.value = ''
  loadList()
}

// 展开/收起某条记忆的记忆闪光点
async function toggleInsights(m: MemItem) {
  m._expanded = !m._expanded
  if (m._expanded && !m._insights) {
    m._insights = await loadInsights(m.id)
  }
}

// 拉取某条记忆的闪光点
async function loadInsights(id: number) {
  try {
    const res = await getMemoryInsights(id)
    return Array.isArray(res) ? res : []
  } catch (e) {
    return []
  }
}

// 用户手动添加闪光点
async function addInsight(m: MemItem) {
  const text = (m._newInsight || '').trim()
  if (!text) {
    UiMessage.warning('先写点什么')
    return
  }
  if (m._adding) return
  m._adding = true
  try {
    await addMemoryInsight(m.id, text)
    m._newInsight = ''
    m._insights = await loadInsights(m.id)
    UiMessage.success('闪光点已记下')
  } catch (e: any) {
    UiMessage.error(e?.message || '添加失败')
  } finally {
    m._adding = false
  }
}

// 删除闪光点
async function removeInsight(m: MemItem, ins: any) {
  try {
    await deleteMemoryInsight(ins.id)
    m._insights = (m._insights || []).filter((x: any) => x.id !== ins.id)
    UiMessage.success('已删除')
  } catch (e: any) {
    UiMessage.error(e?.message || '删除失败')
  }
}

// 父层触发刷新
watch(() => props.refreshTick, () => loadList(), { immediate: true })

// 状态文案
function statusLabel(s?: number) {
  if (s === 1) return '未开场'
  if (s === 2) return '对话中'
  if (s === 3) return '已成念'
  if (s === 4) return '已废弃'
  return ''
}
</script>

<style scoped lang="scss">
.panel-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  margin-bottom: 16px;
}

.panel-title {
  margin: 0;
  font-family: var(--font-display);
  font-size: 19px;
  font-weight: 600;
  line-height: 1.4;
  color: var(--text-primary);
}

.panel-count {
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
}

.search-box {
  position: relative;
  display: flex;
  align-items: center;
  margin-bottom: 16px;
}

.search-box__icon {
  position: absolute;
  left: 12px;
  color: var(--text-muted);
  pointer-events: none;
  z-index: 1;
}

.search-box__input {
  width: 100%;
}
.search-box__input :deep(.ui-input__inner) {
  padding-left: 36px;
}
.search-box__input :deep(input::-webkit-search-cancel-button) {
  display: none;
}

.memory-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.memory-item {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 12px;
  padding: 12px;
  border: 1px solid transparent;
  border-radius: 10px;
  cursor: pointer;
  transition: background-color 0.18s, border-color 0.18s;
}

.memory-item:hover {
  background: var(--bg-elevated);
  border-color: var(--border-subtle);
}

.memory-item.active {
  background: var(--bg-elevated);
  border-color: var(--accent-medium);
}

.memory-item:focus-visible {
  outline: 2px solid var(--accent);
  outline-offset: 2px;
}

.memory-thumb {
  width: 48px;
  height: 48px;
  flex-shrink: 0;
  object-fit: cover;
  border-radius: 6px;
  border: 1px solid var(--border);
  background: var(--surface);
}

.memory-thumb--empty {
  background: var(--accent-soft);
}

.memory-meta {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;
  flex: 1;
}

.memory-title {
  font-family: var(--font-body);
  font-size: 15px;
  font-weight: 600;
  color: var(--text-primary);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.memory-sub {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;
  font-size: 12px;
  color: var(--text-muted);
}

.memory-status {
  font-family: var(--font-ui);
}

.memory-emotion {
  padding: 0 8px;
  font-family: var(--font-ui);
  color: var(--accent-strong);
  background: var(--accent-soft);
  border-radius: 6px;
}

.memory-published {
  font-family: var(--font-ui);
  color: var(--success);
}

.memory-actions {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 0 4px;
  width: 100%;
  padding-left: 60px;
}

.memory-insights {
  width: 100%;
  padding-left: 60px;
}

.insight-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin-top: 8px;
}

.insight-item {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  font-size: 14px;
  line-height: 1.6;
  color: var(--text-secondary);
}

.insight-emotion {
  flex-shrink: 0;
  padding: 0 8px;
  font-size: 12px;
  color: var(--accent-strong);
  background: var(--accent-soft);
  border-radius: 6px;
}

.insight-text {
  flex: 1;
  word-break: break-word;
}

.insight-del {
  flex-shrink: 0;
  padding: 0;
}

.insight-del:hover {
  color: var(--danger) !important;
}

.insight-empty {
  margin: 8px 0 0;
  font-size: 12px;
  line-height: 1.6;
  color: var(--text-muted);
}

.insight-add {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-top: 8px;
}

.insight-input {
  flex: 1;
  min-width: 0;
}

.memory-empty {
  padding: 24px;
  border: 1px dashed var(--border);
  border-radius: 12px;
}

.empty-title {
  margin: 0 0 8px;
  font-family: var(--font-body);
  font-size: 15px;
  font-weight: 600;
  color: var(--text-primary);
}

.empty-tip {
  margin: 0 0 16px;
  font-size: 12px;
  line-height: 1.6;
  color: var(--text-secondary);
}

.empty-guide {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

.empty-guide p {
  display: flex;
  align-items: flex-start;
  gap: 8px;
  margin: 0;
  font-size: 12px;
  line-height: 1.6;
  color: var(--text-secondary);
}

.empty-guide span {
  flex-shrink: 0;
  width: 20px;
  height: 20px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--accent-strong);
  background: var(--accent-soft);
  border-radius: 50%;
}
</style>
