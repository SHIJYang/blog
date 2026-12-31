<template>
  <div class="idea-board-page" v-loading="loading">
    <!-- 工具栏 -->
    <div class="section-card toolbar">
      <div class="toolbar-left">
        <UiSelect v-if="isAdmin" v-model="viewUserId" placeholder="用户筛选" clearable filterable style="width: 200px"
          @change="loadBoard">
          <UiOption v-for="u in userOptions" :key="u.id" :label="(u.nickname || u.username) + ' (#' + u.id + ')'" :value="u.id" />
        </UiSelect>
        <UiInput v-model="keyword" placeholder="搜索想法" clearable style="width: 240px" />
      </div>
      <div class="toolbar-right">
        <UiButton
          :icon="MagicStick"
          @click="$router.push({ path: '/admin/ai', query: { tab: 'capabilities' } })"
        >AI 配置</UiButton>
        <UiverseCtaButton @click="openCreate">新建想法</UiverseCtaButton>
      </div>
    </div>

    <!-- 看板 -->
    <div class="board">
      <div v-for="state in states" :key="state.code" class="board-column"
        :class="{ 'drop-active': dragOverState === state.code }"
        @dragover.prevent="onDragOver(state.code)"
        @dragleave="onDragLeave(state.code)"
        @drop.prevent="onDrop(state.code)">
        <div class="column-header">
          <span class="dot" aria-hidden="true"></span>
          <span class="column-name">{{ state.name }}</span>
          <span class="column-count">{{ filteredIdeas(state.code).length }}</span>
        </div>
        <div class="column-body">
          <div v-for="idea in filteredIdeas(state.code)" :key="idea.id" class="idea-card"
            draggable="true"
            @dragstart="onDragStart(idea)"
            @dragend="onDragEnd">
            <div class="card-top">
              <span class="card-id">#{{ idea.id }}</span>
              <span v-if="isAdmin" class="card-user">{{ idea.username || ('#' + idea.userId) }}</span>
            </div>
            <div class="card-content">{{ idea.content }}</div>
            <div class="card-tags" v-if="idea.tags">
              <UiTag v-for="t in String(idea.tags).split(',').filter(Boolean)" :key="t" size="small" effect="plain">
                {{ t }}
              </UiTag>
            </div>
            <div class="card-foot">
              <span class="priority">P{{ idea.priority ?? 0 }}</span>
              <span class="time">{{ formatDateTime(idea.createTime) }}</span>
              <UiDropdown trigger="click" @command="(cmd) => handleCardCommand(cmd, idea)">
                <UiButton size="small" link type="primary">操作</UiButton>
                <template #dropdown>
                  <UiDropdownMenu>
                    <UiDropdownItem command="edit">编辑</UiDropdownItem>
                    <UiDropdownItem command="move" :disabled="!idea.allowedTargets?.length">状态迁移</UiDropdownItem>
                    <UiDropdownItem command="history">迁移历史</UiDropdownItem>
                    <UiDropdownItem command="analyze" divided>AI 分析</UiDropdownItem>
                    <UiDropdownItem command="challenge">AI 质疑</UiDropdownItem>
                    <UiDropdownItem command="delete" divided>删除</UiDropdownItem>
                  </UiDropdownMenu>
                </template>
              </UiDropdown>
            </div>
          </div>
          <UiEmpty v-if="!filteredIdeas(state.code).length" description="暂无想法" :image-size="50" />
        </div>
      </div>
    </div>

    <!-- 新建 / 编辑 -->
    <UiDialog v-model="editVisible" :title="editForm.id ? '编辑想法' : '新建想法'" width="560px">
      <UiForm label-width="80px">
        <UiFormItem label="内容">
          <UiInput v-model="editForm.content" type="textarea" :rows="6" maxlength="4000" show-word-limit
            placeholder="想法内容" />
        </UiFormItem>
        <UiFormItem label="标签">
          <UiSelect v-model="editForm.tags" multiple filterable allow-create default-first-option
            placeholder="选择或添加标签" style="width: 100%">
            <UiOption v-for="t in tagOptions" :key="t" :label="t" :value="t" />
          </UiSelect>
        </UiFormItem>
        <UiFormItem label="优先级">
          <UiSelect v-model="editForm.priority" style="width: 120px">
            <UiOption v-for="p in 10" :key="p - 1" :label="'P' + (p - 1)" :value="p - 1" />
          </UiSelect>
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="editVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="saving" @click="handleSave">保存</UiverseCtaButton>
        </span>
      </template>
    </UiDialog>

    <!-- 状态迁移 -->
    <UiDialog v-model="moveVisible" title="状态迁移" width="420px">
      <UiForm label-width="80px">
        <UiFormItem label="目标状态">
          <UiSelect v-model="moveForm.toState" style="width: 100%">
            <UiOption v-for="code in moveTargets" :key="code" :label="stateLabel(code)" :value="code" />
          </UiSelect>
        </UiFormItem>
        <UiFormItem label="理由">
          <UiInput v-model="moveForm.reason" type="textarea" :rows="3" maxlength="255" placeholder="可选" />
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="moveVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="moving" @click="handleMove">迁移</UiverseCtaButton>
        </span>
      </template>
    </UiDialog>

    <!-- 迁移历史 -->
    <UiDrawer v-model="historyVisible" title="迁移历史" size="420px">
      <div v-loading="historyLoading">
        <UiTimeline v-if="historyList.length">
          <UiTimelineItem v-for="h in historyList" :key="h.id" :timestamp="formatDateTime(h.createTime)">
            <div class="history-line">
              <b>{{ h.fromState ? stateLabel(h.fromState) : '起点' }}</b>
              <ArrowRight :size="18" class="arrow" aria-label="变为" />
              <b>{{ stateLabel(h.toState) }}</b>
            </div>
            <div v-if="h.reason" class="history-reason">{{ h.reason }}</div>
          </UiTimelineItem>
        </UiTimeline>
        <UiEmpty v-else description="暂无迁移记录" :image-size="60" />
      </div>
    </UiDrawer>

    <!-- AI 分析 / 质疑 -->
    <UiDrawer v-model="analysisVisible" :title="analysisTitle" size="520px">
      <div v-loading="analysisLoading">
        <UiAlert v-if="analysis?.degraded === 1" type="warning" :closable="false" show-icon
          :title="analysis?.result?.message || '模型输出无法解析，已降级为纯文本'" style="margin-bottom:12px;" />
        <template v-if="analysisSections.length">
          <div v-for="sec in analysisSections" :key="sec.key" class="analysis-section">
            <h4>{{ sec.label }}</h4>
            <ul>
              <li v-for="(item, i) in sec.items" :key="i">{{ item }}</li>
            </ul>
          </div>
        </template>
        <pre v-else-if="analysis?.result?.raw" class="raw-text">{{ analysis.result.raw }}</pre>

        <h4 class="prev-title">历史分析</h4>
        <UiCollapse v-if="analysisHistory.length">
          <UiCollapseItem v-for="a in analysisHistory" :key="a.id"
            :title="(a.kind === 'challenge' ? '质疑' : '分析') + ' · ' + formatDateTime(a.createTime)">
            <pre class="raw-text">{{ JSON.stringify(a.result, null, 2) }}</pre>
          </UiCollapseItem>
        </UiCollapse>
        <UiEmpty v-else description="暂无历史分析" :image-size="50" />
      </div>
    </UiDrawer>
  </div>
</template>

<script setup>
import { ref, reactive, computed, onMounted } from 'vue'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Plus, MagicStick } from '@/components/ui/icons'
import { ArrowRight } from 'lucide-vue-next'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import {
  getIdeaBoard,
  createIdea,
  updateIdea,
  deleteIdea,
  moveIdea,
  getIdeaHistory,
  analyzeIdea,
  challengeIdea,
  getIdeaAnalyses
} from '@/api/idea'
import { getUserPage } from '@/api/user'
import { formatDateTime as formatDateTimeFromApi } from '@/utils/format'

const isAdmin = localStorage.getItem('role') === 'ADMIN'
const loading = ref(false)
const keyword = ref('')
const viewUserId = ref(null)
const userOptions = ref([])
const boards = ref([])
const states = ref([])

const editVisible = ref(false)
const saving = ref(false)
const editForm = reactive({ id: null, content: '', tags: [], priority: 0 })
const tagOptions = ref(['产品', '写作', '技术', '生活', '商业', '待验证'])

const moveVisible = ref(false)
const moving = ref(false)
const moveForm = reactive({ id: null, fromState: '', toState: '', reason: '' })
const moveTargets = ref([])

const historyVisible = ref(false)
const historyLoading = ref(false)
const historyList = ref([])

const analysisVisible = ref(false)
const analysisLoading = ref(false)
const analysis = ref(null)
const analysisHistory = ref([])
const analysisTitle = ref('AI 分析')

const draggedIdea = ref(null)
const dragOverState = ref('')

const analysisLabels = {
  claims: '核心主张',
  assumptions: '隐含假设',
  risks: '可能踩的坑',
  questions: '值得追问',
  counterpoints: '反面论据',
  blindSpots: '盲区',
  falsify: '可证伪的观察'
}

const analysisSections = computed(() => {
  const result = analysis.value?.result
  if (!result || typeof result !== 'object') return []
  return Object.keys(analysisLabels)
    .filter((k) => Array.isArray(result[k]) && result[k].length)
    .map((k) => ({ key: k, label: analysisLabels[k], items: result[k] }))
})

function stateLabel(code) {
  const s = states.value.find((x) => x.code === code)
  return s ? s.name : code
}

function filteredIdeas(code) {
  const col = boards.value.find((c) => c.code === code)
  const list = col?.ideas || []
  const kw = keyword.value.trim()
  if (!kw) return list
  return list.filter((i) => (i.content || '').includes(kw) || (i.tags || '').includes(kw))
}

function formatDateTime(t) {
  if (!t) return '-'
  // 统一走 utils/format：无时区串按北京时间解释，带 Z 的 UTC 串也换算过来
  return formatDateTimeFromApi(t) || '-'
}

async function loadBoard() {
  loading.value = true
  try {
    boards.value = await getIdeaBoard(viewUserId.value || undefined) || []
    // 列顺序以 states 为准（boards 已按 sort 返回）
    states.value = boards.value.map((c) => ({
      code: c.code,
      name: c.name,
      sort: c.sort,
      color: c.color,
      isTerminal: c.isTerminal
    }))
  } catch (e) {
    UiMessage.error(e?.message || '加载看板失败')
  } finally {
    loading.value = false
  }
}

async function loadUsers() {
  if (!isAdmin) return
  try {
    const res = await getUserPage({ current: 1, size: 200, keyword: '' })
    userOptions.value = res?.records || []
  } catch (e) {
    userOptions.value = []
  }
}

// ==================== 新建 / 编辑 ====================
function openCreate() {
  editForm.id = null
  editForm.content = ''
  editForm.tags = []
  editForm.priority = 0
  editVisible.value = true
}

function openEdit(idea) {
  editForm.id = idea.id
  editForm.content = idea.content || ''
  editForm.tags = idea.tags ? String(idea.tags).split(',').filter(Boolean) : []
  editForm.priority = idea.priority ?? 0
  editVisible.value = true
}

async function handleSave() {
  if (!editForm.content.trim()) {
    UiMessage.warning('想法内容不能为空')
    return
  }
  saving.value = true
  const payload = {
    content: editForm.content.trim(),
    tags: editForm.tags,
    priority: editForm.priority
  }
  try {
    if (editForm.id) {
      await updateIdea(editForm.id, payload, viewUserId.value || undefined)
    } else {
      await createIdea(payload)
    }
    UiMessage.success('已保存')
    editVisible.value = false
    loadBoard()
  } catch (e) {
    UiMessage.error(e?.message || '保存失败')
  } finally {
    saving.value = false
  }
}

// ==================== 状态迁移 ====================
function openMove(idea) {
  moveForm.id = idea.id
  moveForm.fromState = idea.state
  moveTargets.value = idea.allowedTargets || []
  moveForm.toState = moveTargets.value[0] || ''
  moveForm.reason = ''
  moveVisible.value = true
}

async function handleMove() {
  if (!moveForm.toState) {
    UiMessage.warning('请选择目标状态')
    return
  }
  moving.value = true
  try {
    await moveIdea(moveForm.id, moveForm.toState, moveForm.reason, viewUserId.value || undefined)
    UiMessage.success('状态已迁移')
    moveVisible.value = false
    loadBoard()
  } catch (e) {
    UiMessage.error(e?.message || '迁移失败')
  } finally {
    moving.value = false
  }
}

// ==================== 拖拽 ====================
function onDragStart(idea) {
  draggedIdea.value = idea
}

function onDragEnd() {
  draggedIdea.value = null
  dragOverState.value = ''
}

function onDragOver(code) {
  if (draggedIdea.value && draggedIdea.value.state !== code) {
    dragOverState.value = code
  }
}

function onDragLeave(code) {
  if (dragOverState.value === code) {
    dragOverState.value = ''
  }
}

async function onDrop(code) {
  const idea = draggedIdea.value
  dragOverState.value = ''
  draggedIdea.value = null
  if (!idea || idea.state === code) return
  try {
    await moveIdea(idea.id, code, '看板拖拽', viewUserId.value || undefined)
    UiMessage.success('已移动到「' + stateLabel(code) + '」')
    loadBoard()
  } catch (e) {
    UiMessage.error(e?.message || '不允许的迁移')
  }
}

// ==================== 历史 ====================
async function openHistory(idea) {
  historyVisible.value = true
  historyLoading.value = true
  historyList.value = []
  try {
    historyList.value = await getIdeaHistory(idea.id, viewUserId.value || undefined) || []
  } catch (e) {
    UiMessage.error(e?.message || '加载历史失败')
  } finally {
    historyLoading.value = false
  }
}

// ==================== AI ====================
async function runAnalysis(idea, kind) {
  analysisVisible.value = true
  analysisLoading.value = true
  analysis.value = null
  analysisHistory.value = []
  analysisTitle.value = kind === 'challenge' ? 'AI 质疑' : 'AI 分析'
  try {
    analysis.value = kind === 'challenge'
      ? await challengeIdea(idea.id, viewUserId.value || undefined)
      : await analyzeIdea(idea.id, viewUserId.value || undefined)
    analysisHistory.value = await getIdeaAnalyses(idea.id, undefined, viewUserId.value || undefined) || []
  } catch (e) {
    UiMessage.error(e?.message || 'AI 调用失败')
  } finally {
    analysisLoading.value = false
  }
}

// ==================== 菜单 ====================
async function handleCardCommand(cmd, idea) {
  if (cmd === 'edit') return openEdit(idea)
  if (cmd === 'move') return openMove(idea)
  if (cmd === 'history') return openHistory(idea)
  if (cmd === 'analyze') return runAnalysis(idea, 'analyze')
  if (cmd === 'challenge') return runAnalysis(idea, 'challenge')
  if (cmd === 'delete') {
    try {
      await UiMessageBox.confirm(`确定删除想法 #${idea.id}？删除后不进回收站。`, '删除确认', {
        confirmButtonText: '删除',
        cancelButtonText: '取消',
        type: 'warning'
      })
      await deleteIdea(idea.id, viewUserId.value || undefined)
      UiMessage.success('已删除')
      loadBoard()
    } catch (e) { /* 用户取消 */ }
  }
}

onMounted(() => {
  loadUsers()
  loadBoard()
})
</script>

<style lang="scss" scoped>
.idea-board-page {
  padding: 4px;
}

.toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
  padding: 12px 16px;
  margin-bottom: 16px;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 12px;
}

.toolbar-left,
.toolbar-right {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
}

.board {
  display: grid;
  grid-template-columns: repeat(6, minmax(220px, 1fr));
  gap: 12px;
  overflow-x: auto;
  padding-bottom: 8px;
}

.board-column {
  background: var(--bg);
  border-radius: 12px;
  min-height: 260px;
  display: flex;
  flex-direction: column;
  border: 1px dashed transparent;
  transition: border-color 0.15s, background-color 0.15s;

  &.drop-active {
    border-color: var(--accent-strong);
    background: var(--accent-soft);
  }
}

.column-header {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 12px;
  border-bottom: 1px solid var(--border-subtle);
  font-size: 14px;
  font-weight: 600;
  color: var(--text-primary);
}

.dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: var(--text-muted);
  opacity: 0.5;
}

.column-count {
  margin-left: auto;
  font-size: 12px;
  color: var(--text-muted);
  background: var(--surface);
  border-radius: 6px;
  padding: 0 8px;
}

.column-body {
  padding: 8px;
  display: flex;
  flex-direction: column;
  gap: 8px;
  overflow-y: auto;
  max-height: 62vh;
}

.idea-card {
  background: var(--bg-elevated);
  border: 1px solid var(--border-subtle);
  border-radius: 10px;
  padding: 12px;
  cursor: grab;
  transition: border-color 0.15s;

  &:hover {
    border-color: var(--border-strong, var(--border));
  }
}

.card-top {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 12px;
  color: var(--text-muted);
}

.card-user {
  margin-left: auto;
}

.card-content {
  margin: 8px 0;
  font-size: 14px;
  line-height: 1.6;
  color: var(--text-primary);
  display: -webkit-box;
  -webkit-line-clamp: 4;
  -webkit-box-orient: vertical;
  overflow: hidden;
  white-space: pre-wrap;
}

.card-tags {
  display: flex;
  flex-wrap: wrap;
  gap: 4px;
  margin-bottom: 8px;
}

.card-foot {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 12px;
  color: var(--text-muted);
}

.priority {
  font-weight: 600;
  color: var(--warning);
}

.time {
  margin-left: auto;
}

.tip {
  font-size: 12px;
  color: var(--text-muted);
  margin: 0;
}

.history-line {
  display: flex;
  align-items: center;
  gap: 8px;
  font-size: 14px;
}

.arrow {
  flex: none;
  color: var(--text-muted);
}

.history-reason {
  font-size: 12px;
  color: var(--text-muted);
  margin-top: 4px;
}

.analysis-section {
  margin-bottom: 16px;

  h4 {
    margin: 0 0 8px;
    font-size: 15px;
    font-weight: 600;
    color: var(--text-primary);
  }

  ul {
    margin: 0;
    padding-left: 16px;
    color: var(--text-secondary);
    font-size: 14px;
    line-height: 1.6;
  }
}

.raw-text {
  white-space: pre-wrap;
  word-break: break-word;
  background: var(--bg);
  padding: 12px;
  border-radius: 6px;
  font-family: var(--font-mono);
  font-size: 12px;
  line-height: 1.6;
  color: var(--text-secondary);
}

.analysis-meta {
  font-size: 12px;
  color: var(--text-muted);
  margin: 8px 0 16px;
}

.prev-title {
  font-size: 14px;
  font-weight: 600;
  margin: 16px 0 8px;
  color: var(--text-primary);
}

@media (max-width: 1200px) {
  .board {
    grid-template-columns: repeat(6, 240px);
  }
}

@media (max-width: 760px) {
  .board {
    grid-template-columns: repeat(6, 200px);
  }

  .toolbar {
    padding: 12px;
    gap: 8px;
  }

  .toolbar-left,
  .toolbar-right {
    width: 100%;
  }

  .toolbar-left > .ui-select,
  .toolbar-left > .ui-input {
    width: 100% !important;
  }

  .toolbar-right .ui-btn {
    flex: 1;
  }
}
</style>
