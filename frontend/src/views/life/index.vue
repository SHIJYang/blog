<template>
  <div class="life-page container">
    <header class="page-head">
      <h1 class="page-head__title">拾光碎念</h1>
    </header>

    <!-- 未登录 -->
    <div v-if="!loggedIn" class="life-gate">
      <UiButton type="primary" size="large" @click="goLogin">登录后开始记录</UiButton>
    </div>

    <!-- 已登录 -->
    <div v-else class="life-workspace">
      <!-- 左侧：上传 + 记忆列表 -->
      <aside class="life-side">
        <MemoryUploader @created="handleCreated" />
        <div class="memory-section">
          <MemoryListPanel
            :active-id="currentMemoryId"
            :refresh-tick="refreshTick"
            @select="handleSelect"
            @edit="handleEdit"
            @condense="handleCondense"
            @publish="handlePublish"
            @privacy="handlePrivacy"
            @abandon="handleAbandon"
          />
        </div>
      </aside>

      <!-- 右侧：对话区 -->
      <main class="life-main">
        <div v-if="!currentMemoryId" class="life-empty">
          <p class="life-empty__title">选择一条记忆</p>
          <p class="life-empty__sub">从左侧上传照片或选择已有记忆，小念会陪你一起整理这段时光。</p>
        </div>
        <ChatConversation
          v-else
          :memory-id="currentMemoryId"
          :cover="currentCover"
          :title="currentTitle"
          :emotions="currentEmotions"
          @message-sent="doRefresh"
        />
      </main>
    </div>

    <!-- 编辑记忆弹窗 -->
    <MemoryEditDialog v-model="editVisible" :memory-id="editMemoryId" @saved="doRefresh" />

    <!-- 隐私设置弹窗 -->
    <MemoryPrivacyDialog
      v-model="privacyVisible"
      :memory-id="privacyMemoryId"
      :current="privacyCurrent"
      @saved="doRefresh"
    />
  </div>
</template>

<script setup lang="ts">
import { ref, computed } from 'vue'
import { useRouter } from 'vue-router'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'

import MemoryUploader from '@/components/memory/MemoryUploader.vue'
import MemoryListPanel, { type MemItem } from '@/components/memory/MemoryListPanel.vue'
import ChatConversation from '@/components/memory/ChatConversation.vue'
import MemoryEditDialog from '@/components/memory/MemoryEditDialog.vue'
import MemoryPrivacyDialog from '@/components/memory/MemoryPrivacyDialog.vue'
import { condenseMemory, publishMemory, abandonMemory } from '@/api/memory'

const router = useRouter()

// ============ 登录态 ============
const loggedIn = computed(() => !!localStorage.getItem('token'))
function goLogin() {
  router.push({ path: '/login', query: { redirect: '/life' } })
}

// ============ 当前选中记忆（单一数据源） ============
const currentMemoryId = ref<number | null>(null)
const currentCover = ref('')
const currentTitle = ref('')
const currentEmotions = ref('')
const refreshTick = ref(0)

// 列表操作后触发刷新
function doRefresh() {
  refreshTick.value++
}

// 上传创建成功后：刷新列表 + 进入该记忆对话
function handleCreated(note: any) {
  doRefresh()
  if (note?.id) {
    currentMemoryId.value = note.id
    currentCover.value = note.coverThumb || note.coverPhoto || ''
    currentTitle.value = note.autoTitle || '我的记忆'
    currentEmotions.value = note.emotions || ''
  }
}

// 选中某条记忆 → 进入对话
function handleSelect(m: MemItem) {
  currentMemoryId.value = m.id
  currentCover.value = m.coverThumb || m.coverPhoto || ''
  currentTitle.value = m.autoTitle || '我的记忆'
  currentEmotions.value = m.emotions || ''
}

// ============ 编辑 ============
const editVisible = ref(false)
const editMemoryId = ref<number | null>(null)
function handleEdit(m: MemItem) {
  editMemoryId.value = m.id
  editVisible.value = true
}

// ============ 凝聚（对话中 → 已成念） ============
function handleCondense(m: MemItem) {
  UiMessageBox.confirm(`将把「${m.autoTitle || '这条记忆'}」凝聚为日记，是否继续？`, '凝聚确认', {
    confirmButtonText: '凝聚',
    cancelButtonText: '取消',
    type: 'info'
  })
    .then(async () => {
      try {
        await condenseMemory(m.id, undefined)
        UiMessage.success('凝聚完成')
        doRefresh()
      } catch (e: any) {
        UiMessage.error(e?.message || '凝聚失败')
      }
    })
    .catch(() => {})
}

// ============ 发布（已成念 → 博客文章） ============
function handlePublish(m: MemItem) {
  UiMessageBox.confirm(`把「${m.autoTitle || '这条记忆'}」发布为博客文章？`, '发布确认', {
    confirmButtonText: '发布',
    cancelButtonText: '取消',
    type: 'info'
  })
    .then(async () => {
      try {
        await publishMemory(m.id)
        UiMessage.success('已发布为文章')
        doRefresh()
      } catch (e: any) {
        UiMessage.error(e?.message || '发布失败')
      }
    })
    .catch(() => {})
}

// ============ 隐私 ============
const privacyVisible = ref(false)
const privacyMemoryId = ref<number | null>(null)
const privacyCurrent = ref(1)
function handlePrivacy(m: MemItem) {
  privacyMemoryId.value = m.id
  privacyCurrent.value = m.privacy ?? 1
  privacyVisible.value = true
}

// ============ 废弃（删除） ============
function handleAbandon(m: MemItem) {
  UiMessageBox.confirm(`确定废弃「${m.autoTitle || '这条记忆'}」吗？废弃后不可恢复。`, '废弃确认', {
    confirmButtonText: '确定废弃',
    cancelButtonText: '取消',
    type: 'warning'
  })
    .then(async () => {
      try {
        await abandonMemory(m.id)
        UiMessage.success('已废弃')
        if (currentMemoryId.value === m.id) {
          currentMemoryId.value = null
        }
        doRefresh()
      } catch (e: any) {
        UiMessage.error(e?.message || '操作失败')
      }
    })
    .catch(() => {})
}
</script>

<style scoped lang="scss">
.life-page {
  padding-bottom: 24px;
}

.life-gate {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 24px;
  padding: 48px;
  border: 1px dashed var(--border);
  border-radius: 12px;
  background: var(--bg-elevated);
}

.life-gate__text {
  margin: 0;
  font-family: var(--font-body);
  font-size: 19px;
  color: var(--text-secondary);
}

.life-workspace {
  display: grid;
  grid-template-columns: 320px minmax(0, 1fr);
  gap: 24px;
  align-items: start;
}

.memory-section {
  margin-top: 24px;
}

.life-main {
  min-width: 0;
  min-height: 560px;
  display: flex;
  flex-direction: column;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 12px;
  overflow: hidden;
}

.life-empty {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 8px;
  padding: 48px 24px;
  text-align: center;
}

.life-empty__title {
  margin: 0;
  font-family: var(--font-display);
  font-size: var(--fs-title);
  font-weight: 500;
  color: var(--text-primary);
}

.life-empty__sub {
  margin: 0;
  max-width: 360px;
  font-family: var(--font-body);
  font-size: 14px;
  line-height: 1.6;
  color: var(--text-muted);
}

@media (max-width: 900px) {
  .life-workspace {
    grid-template-columns: 1fr;
    gap: 24px;
  }

  .life-main {
    min-height: 440px;
  }
}

@media (max-width: 640px) {
  .life-gate {
    padding: 32px 16px;
  }
}
</style>
