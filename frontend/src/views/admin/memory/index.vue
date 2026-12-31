<template>
  <div class="memory-management" v-loading="pageLoading">
    <!-- 头部分区 -->
    <div class="section-card">
      <div class="section-header">
        <h3>记忆总览</h3>
        <div class="header-actions">
          <UiUpload :show-file-list="false" :auto-upload="false" :before-upload="beforeUpload"
            accept="image/*">
            <UiverseCtaButton :loading="uploading">上传照片创建记忆</UiverseCtaButton>
          </UiUpload>
        </div>
      </div>
      <div v-if="stat" class="stat-grid">
        <div class="stat-item">
          <div class="stat-value">{{ stat.continueDays ?? 0 }}</div>
          <div class="stat-label">连续记录</div>
        </div>
        <div class="stat-item">
          <div class="stat-value">{{ stat.totalMemory ?? 0 }}</div>
          <div class="stat-label">累计记忆</div>
        </div>
        <div class="stat-item">
          <div class="stat-value">{{ stat.chattingCount ?? 0 }}</div>
          <div class="stat-label">进行中</div>
        </div>
        <div class="stat-item">
          <div class="stat-value stat-date">{{ formatDateTime(stat.lastRecordTime) }}</div>
          <div class="stat-label">最后记录</div>
        </div>
      </div>
      <UiEmpty v-else description="暂无统计数据" :image-size="60" />

      <!-- 情绪锚点分布 -->
      <div v-if="emotionStats.length" class="emotion-block">
        <div class="emotion-header">
          <span class="emotion-title">情绪分布</span>
          <UiButton size="small" :loading="mergingEmotion" link type="primary" @click="handleMergeEmotions">归并情绪标签</UiButton>
        </div>
        <div class="emotion-tags">
          <UiTag v-for="item in emotionStats" :key="item.emotion" size="large" round class="emotion-tag">
            {{ item.emotion }}
            <span class="emotion-count">×{{ item.count }}</span>
          </UiTag>
        </div>
      </div>
      <UiEmpty v-else description="暂无情绪标签" :image-size="60" />
    </div>

    <!-- 列表筛选 -->
    <div class="section-card">
      <div class="filter-bar">
        <UiSelect v-if="isAdmin" v-model="queryParams.userId" placeholder="全部用户" clearable filterable style="width: 160px"
          @change="handleSearch">
          <UiOption v-for="u in userOptions" :key="u.id" :label="(u.nickname || u.username) + ' (#' + u.id + ')'" :value="u.id" />
        </UiSelect>
        <UiInput v-model="queryParams.keyword" placeholder="搜索标题 / 对话 / 日记" clearable style="width: 230px"
          @clear="handleSearch" @keyup.enter="handleSearch">
          <template #append>
            <UiButton :icon="Search" aria-label="搜索记忆" @click="handleSearch" />
          </template>
        </UiInput>
        <UiSelect v-model="queryParams.status" placeholder="全部状态" clearable style="width: 130px"
          @change="handleSearch">
          <UiOption label="未开始" :value="1" />
          <UiOption label="对话中" :value="2" />
          <UiOption label="已成念" :value="3" />
          <UiOption label="已废弃" :value="4" />
        </UiSelect>
        <div class="pin-bar">
          <span v-if="!pinStatus.hasPin" class="pin-state">未设置 PIN</span>
          <template v-else>
            <span class="pin-state" :class="{ 'is-unlocked': pinStatus.unlocked }">
              {{ pinStatus.unlocked ? '封存已解锁' : '封存已锁定' }}
            </span>
            <UiButton v-if="!pinStatus.unlocked" size="small" link type="primary" @click="openPinVerify">输入 PIN</UiButton>
          </template>
          <UiButton size="small" link @click="openPinSet">{{ pinStatus.hasPin ? '重置 PIN' : '设置 PIN' }}</UiButton>
        </div>
      </div>
    </div>

    <!-- 数据表格 -->
    <div class="section-card">
      <UiTable :data="tableData" v-loading="loading" border style="width: 100%">
        <UiTableColumn prop="id" label="ID" width="70" align="center" />
        <UiTableColumn v-if="isAdmin" width="120" align="center">
          <template #header><span>用户</span></template>
          <template #default="scope">
            <span>{{ scope.row.username || ('#' + scope.row.userId) }}</span>
          </template>
        </UiTableColumn>
        <UiTableColumn label="封面" width="90" align="center">
          <template #default="scope">
            <UiImage v-if="scope.row.coverThumb || scope.row.coverPhoto" :src="photoUrl(scope.row.coverThumb || scope.row.coverPhoto)" style="width: 60px; height: 60px; border-radius: 6px;"
              fit="cover" />
            <span v-else class="text-secondary">无</span>
          </template>
        </UiTableColumn>
        <UiTableColumn label="标题" min-width="160" show-overflow-tooltip>
          <template #default="scope">
            {{ scope.row.autoTitle || '(未命名)' }}
          </template>
        </UiTableColumn>
        <UiTableColumn label="日记摘要" min-width="220" show-overflow-tooltip>
          <template #default="scope">{{ scope.row.diaryPreview || '-' }}</template>
        </UiTableColumn>
        <UiTableColumn label="消息数" width="80" align="center">
          <template #default="scope">{{ scope.row.messageCount ?? 0 }}</template>
        </UiTableColumn>
        <UiTableColumn label="情绪" width="140" align="center">
          <template #default="scope">
            <template v-if="scope.row.emotions">
              <UiTag v-for="e in scope.row.emotions.split(',').slice(0,3)" :key="e" size="small" type="warning" style="margin:2px;">
                {{ e }}
              </UiTag>
            </template>
            <span v-else class="text-secondary">-</span>
          </template>
        </UiTableColumn>
        <UiTableColumn label="隐私" width="90" align="center">
          <template #default="scope">
            <UiTag :type="getPrivacyType(scope.row.privacy)">{{ getPrivacyLabel(scope.row.privacy) }}</UiTag>
          </template>
        </UiTableColumn>
        <UiTableColumn label="状态" width="100" align="center">
          <template #default="scope">
            <UiTag :type="getStatusType(scope.row.status)">{{ getStatusLabel(scope.row.status) }}</UiTag>
          </template>
        </UiTableColumn>
        <UiTableColumn prop="createTime" label="创建时间" width="160" align="center" :formatter="timeCell" />
        <!-- 发布状态 -->
        <UiTableColumn label="文章" width="110" align="center">
          <template #default="scope">
            <UiLink v-if="scope.row.publishedArticleId" type="success" underline="never"
              @click="openArticle(scope.row.publishedArticleId)">
              已发布
            </UiLink>
            <span v-else class="text-secondary">未发布</span>
          </template>
        </UiTableColumn>

        <UiTableColumn label="操作" width="360" align="center" fixed="right">
          <template #default="scope">
            <UiButton size="small" link type="primary" @click="openDetail(scope.row)">详情</UiButton>
            <template v-if="!isAdmin || scope.row.mine">
              <UiButton size="small" link @click="openEditDialog(scope.row)">编辑</UiButton>
              <UiButton v-if="scope.row.status === 3 && !scope.row.publishedArticleId" size="small" link type="success"
                @click="handlePublish(scope.row)">转文章</UiButton>
              <UiButton size="small" link @click="openCondense(scope.row)">浓缩</UiButton>
              <UiButton size="small" link type="warning" @click="openChat(scope.row)">对话</UiButton>
              <UiButton size="small" link type="info" @click="openPrivacy(scope.row)">隐私</UiButton>
              <UiButton v-if="scope.row.status !== 4" size="small" link type="danger" @click="handleAbandon(scope.row)">废弃</UiButton>
            </template>
          </template>
        </UiTableColumn>
      </UiTable>

      <div class="pagination-container">
        <UiPagination v-model:current-page="queryParams.current" v-model:page-size="queryParams.size"
          :page-sizes="[10, 20, 50]" layout="total, sizes, prev, pager, next, jumper" :total="total"
          @size-change="handleSizeChange" @current-change="handleCurrentChange" />
      </div>
    </div>

    <!-- 详情弹窗 -->
    <UiDialog v-model="detailVisible" title="记忆详情" width="680px">
      <div v-loading="detailLoading" class="detail-body">
        <template v-if="currentDetail">
          <div class="detail-note">
            <p><b>ID：</b>{{ currentDetail.note?.id }}</p>
            <p><b>标题：</b>{{ currentDetail.note?.autoTitle || '-' }}</p>
            <p><b>状态：</b>{{ getStatusLabel(currentDetail.note?.status) }}</p>
            <p><b>隐私：</b>{{ getPrivacyLabel(currentDetail.note?.privacy) }}</p>
            <p v-if="currentDetail.note?.emotions"><b>情绪：</b>{{ currentDetail.note.emotions }}</p>
            <p><b>创建时间：</b>{{ formatDateTime(currentDetail.note?.createTime) }}</p>
            <p><b>封面：</b>
              <UiImage v-if="currentDetail.note?.coverPhoto" :src="photoUrl(currentDetail.note.coverPhoto)" style="width:120px; border-radius:6px;"
                fit="cover" />
              <span v-else>-</span>
            </p>
          </div>

          <div v-if="currentDetail.note?.finalDiary" class="detail-section">
            <h4>日记正文</h4>
            <pre class="diary-pre">{{ currentDetail.note.finalDiary }}</pre>
          </div>

          <div v-if="currentDetail.messages?.length" class="detail-section">
            <h4>对话记录（{{ currentDetail.messages.length }}）</h4>
            <div v-for="m in currentDetail.messages" :key="m.id" class="msg-item" :class="'type-' + (m.msgType || 1)">
              <span v-if="m.imgUrl" class="msg-img"><UiImage :src="photoUrl(m.imgUrl)" style="max-width:180px; border-radius:6px;" fit="cover" /></span>
              <span v-if="m.content" class="msg-text">{{ m.content }}</span>
              <span class="msg-time">{{ formatDateTime(m.createTime) }}</span>
            </div>
          </div>

          <!-- AI 开场白 -->
          <div v-if="openingText" class="detail-section">
            <h4>AI 开场白</h4>
            <p class="opening-text">{{ openingText }}</p>
          </div>

          <div v-if="!currentDetail.note && !currentDetail.messages?.length" class="text-secondary">（无更多数据）</div>
        </template>
      </div>
    </UiDialog>

    <!-- 浓缩弹窗 -->
    <UiDialog v-model="condenseVisible" title="凝聚记忆" width="480px">
      <UiForm label-width="80px">
        <UiFormItem label="标题">
          <UiInput v-model="condenseForm.customTitle" placeholder="可选，留空由 AI 命名" clearable />
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="condenseVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="condenseLoading" @click="handleCondense">凝聚</UiverseCtaButton>
        </span>
      </template>
    </UiDialog>

    <!-- 隐私设置弹窗 -->
    <UiDialog v-model="privacyVisible" title="设置记忆隐私" width="480px">
      <UiForm label-width="80px">
        <UiFormItem label="隐私等级">
          <UiRadioGroup v-model="privacyForm.privacy" class="privacy-group">
            <UiRadio :value="0">公开 · 同步为博客文章</UiRadio>
            <UiRadio :value="1">私密 · 仅本人可见</UiRadio>
            <UiRadio :value="2">封存 · 需 PIN 解锁</UiRadio>
          </UiRadioGroup>
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="privacyVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="privacyLoading" @click="handleSetPrivacy">保存</UiverseCtaButton>
        </span>
      </template>
    </UiDialog>

    <!-- 编辑记忆弹窗 -->
    <UiDialog v-model="editVisible" title="编辑记忆" width="560px">
      <UiForm label-width="80px">
        <UiFormItem label="标题">
          <UiInput v-model="editForm.autoTitle" placeholder="标题" maxlength="100" />
        </UiFormItem>
        <UiFormItem label="情绪标签">
          <UiSelect v-model="editForm.emotions" multiple filterable allow-create default-first-option
            placeholder="情绪标签" style="width: 100%">
            <UiOption v-for="e in emotionOptions" :key="e" :label="e" :value="e" />
          </UiSelect>
        </UiFormItem>
        <UiFormItem label="正文">
          <UiInput v-model="editForm.finalDiary" type="textarea" :rows="6" placeholder="正文" />
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="editVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="editSaving" @click="handleEditSave">保存</UiverseCtaButton>
        </span>
      </template>
    </UiDialog>

    <!-- 对话弹窗 -->
    <UiDialog v-model="chatVisible" title="与记忆对话" width="560px">
      <div class="chat-box" v-loading="chatLoading">
        <div class="chat-persona-row">
          <span class="chat-persona-label">AI 性格</span>
          <UiSelect
            :model-value="activePersona"
            size="small"
            style="width: 210px"
            :loading="personaSaving"
            placeholder="选择人设"
            @change="handlePersonaChange"
          >
            <UiOption
              v-for="persona in personaOptions"
              :key="persona.code"
              :label="persona.name"
              :value="persona.code"
            />
          </UiSelect>
        </div>
        <div v-if="chatHistory.length" class="chat-history">
          <div
            v-for="(item, i) in chatHistory"
            :key="i"
            class="chat-msg"
            :class="[item.role, { 'is-streaming': item.streaming }]"
          >
            <div class="chat-role">{{ item.role === 'me' ? '我' : 'AI' }}</div>
            <div v-if="item.role === 'ai' && item.streaming" class="chat-content chat-content--streaming">
              <UiverseBouncingDots v-if="!item.content" />
              <DawnStreamingAnswer v-else :content="item.content" :streaming="true" />
            </div>
            <div v-else class="chat-content">{{ item.content }}</div>
            <ul v-if="item.toolsUsed?.length" class="chat-tool-list">
              <DawnToolCall
                v-for="tool in item.toolsUsed"
                :key="tool"
                :name="tool"
                :detail="tool"
                status="done"
              />
            </ul>
            <div v-if="item.relatedMemories?.length" class="chat-recalls">
              <DawnMemoryChips :items="item.relatedMemories" />
            </div>
          </div>
        </div>
        <UiEmpty v-else description="暂无消息" :image-size="60" />

        <div class="chat-input-bar">
          <DawnPromptComposer
            v-model="chatForm.content"
            :busy="chatSending"
            placeholder="输入消息"
            @send="handleChatSend"
            @stop="stopChatSend"
          />
        </div>
      </div>
    </UiDialog>
    <!-- 设置封存 PIN -->
    <UiDialog v-model="pinSetVisible" title="设置封存 PIN" width="400px">
      <UiForm label-width="80px">
        <UiFormItem label="新 PIN">
          <UiInput v-model="pinForm.pin" type="password" maxlength="6" show-password placeholder="4~6 位数字" />
        </UiFormItem>
        <UiFormItem label="确认 PIN">
          <UiInput v-model="pinForm.confirm" type="password" maxlength="6" show-password placeholder="再次输入" />
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="pinSetVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="pinSaving" @click="handlePinSet">保存</UiverseCtaButton>
        </span>
      </template>
    </UiDialog>

    <!-- 解锁封存 -->
    <UiDialog v-model="pinVerifyVisible" title="解锁封存记忆" width="380px">
      <UiForm label-width="60px">
        <UiFormItem label="PIN">
          <UiInput v-model="verifyForm.pin" type="password" maxlength="6" show-password placeholder="PIN" @keyup.enter="handlePinVerify" />
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="pinVerifyVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="pinVerifying" @click="handlePinVerify">解锁</UiverseCtaButton>
        </span>
      </template>
    </UiDialog>
  </div>
</template>

<script setup>
import { ref, reactive, computed, onMounted } from 'vue'
import { useRouter } from 'vue-router'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Search } from '@/components/ui/icons'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import {
  getMemoryStat,
  getMemoryList,
  searchMemory,
  getMemoryDetail,
  getMemoryOpening,
  createMemory,
  publishMemory,
  abandonMemory,
  condenseMemory,
  chatSendMemoryStream,
  setMemoryPrivacy,
  getMemoryEmotionStats,
  mergeMemoryEmotions,
  updateMemory,
  getMemoryPinStatus,
  setMemoryPin,
  verifyMemoryPin
} from '@/api/memory'
import DawnPromptComposer from '@/components/dawn/DawnPromptComposer.vue'
import DawnToolCall from '@/components/dawn/DawnToolCall.vue'
import DawnMemoryChips from '@/components/dawn/DawnMemoryChips.vue'
import DawnStreamingAnswer from '@/components/dawn/DawnStreamingAnswer.vue'
import UiverseBouncingDots from '@/components/uiverse/UiverseBouncingDots.vue'
import { getUserPage } from '@/api/user'
import { getAiPersonas, selectAiPersona } from '@/api/aiAgent'
import { photoUrl } from '@/utils/photo'
import { formatDateTime as formatDateTimeFromApi } from '@/utils/format'

const router = useRouter()

// ============ 状态 ============
const pageLoading = ref(false)
const loading = ref(false)
const uploading = ref(false)
const detailLoading = ref(false)
const condenseLoading = ref(false)
const chatLoading = ref(false)
const chatSending = ref(false)

const stat = ref(null)
const tableData = ref([])
const total = ref(0)
const emotionStats = ref([])
const mergingEmotion = ref(false)
const isAdmin = localStorage.getItem('role') === 'ADMIN'
const userOptions = ref([])

const detailVisible = ref(false)
const condenseVisible = ref(false)
const chatVisible = ref(false)
const privacyVisible = ref(false)
const privacyLoading = ref(false)
const privacyForm = reactive({ memoryId: null, privacy: 1 })

// 封存 PIN
const pinStatus = ref({ hasPin: false, locked: false, unlocked: false })
const pinSetVisible = ref(false)
const pinVerifyVisible = ref(false)
const pinSaving = ref(false)
const pinVerifying = ref(false)
const pinForm = reactive({ pin: '', confirm: '' })
const verifyForm = reactive({ pin: '' })

// 编辑
const editVisible = ref(false)
const editSaving = ref(false)
const editForm = reactive({ memoryId: null, autoTitle: '', emotions: [], finalDiary: '' })
const emotionOptions = ref([])

const currentDetail = ref(null)
const openingText = ref('')
const condenseForm = reactive({ memoryId: null, customTitle: '' })
const chatForm = reactive({ memoryId: null, content: '' })
const chatHistory = ref([])
const personaOptions = ref([])
const activePersona = ref('')
const personaSaving = ref(false)

const queryParams = reactive({
  current: 1,
  size: 10,
  keyword: '',
  status: null,
  order: 'create_desc',
  userId: null
})

// ============ 列表（后端返回 MyBatis-Plus Page: { records, total, size, current, pages }） ============
async function getList() {
  loading.value = true
  try {
    let res
    if (queryParams.keyword) {
      res = await searchMemory({
        keyword: queryParams.keyword,
        current: queryParams.current,
        size: queryParams.size
      }, queryParams.userId || undefined, true)
    } else {
      res = await getMemoryList({
        current: queryParams.current,
        size: queryParams.size,
        status: queryParams.status,
        order: queryParams.order
      }, queryParams.userId || undefined, true)
    }
    tableData.value = res?.records || []
    total.value = res?.total || 0
  } catch (e) {
    UiMessage.error(e?.message || '获取记忆列表失败')
  } finally {
    loading.value = false
  }
}

// ============ 统计 ============
async function loadStat() {
  try {
    const res = await getMemoryStat(queryParams.userId || undefined)
    stat.value = res || null
  } catch (e) {
    stat.value = null
  }
}

// ============ 操作栏 ============
const handleSearch = () => {
  queryParams.current = 1
  getList()
}

const handleSizeChange = (val) => {
  queryParams.size = val
  getList()
}

const handleCurrentChange = (val) => {
  queryParams.current = val
  getList()
}

// ============ 上传创建 ============
function beforeUpload(file) {
  uploading.value = true
  ;(async () => {
    try {
      await createMemory(file)
      UiMessage.success('记忆创建成功')
      loadStat()
      getList()
    } catch (e) {
      UiMessage.error(e?.message || '上传失败')
    } finally {
      uploading.value = false
    }
  })()
  return false // 阻止默认上传，由我们手动处理
}

// ============ 详情 + AI 开场白 ============
async function openDetail(row) {
  detailVisible.value = true
  detailLoading.value = true
  currentDetail.value = null
  openingText.value = ''
  try {
    const res = await getMemoryDetail(row.id, true)
    currentDetail.value = res || null
    // AI 开场白
    const opening = await getMemoryOpening(row.id).catch(() => null)
    openingText.value = opening?.opening || ''
  } catch (e) {
    UiMessage.error(e?.message || '加载详情失败')
  } finally {
    detailLoading.value = false
  }
}

// 打开发布后的文章
function openArticle(articleId) {
  router.push({ name: 'ArticleBrowse', params: { id: articleId } })
}

// ============ 转文章（日记 → 博客文章，幂等） ============
async function handlePublish(row) {
  UiMessageBox.confirm(`将把记忆 #${row.id}「${row.autoTitle || ''}」转为博客文章，是否继续？`, '发布为文章', {
    confirmButtonText: '发布',
    cancelButtonText: '取消',
    type: 'info'
  }).then(async () => {
    try {
      const articleId = await publishMemory(row.id)
      UiMessage.success('已发布为文章')
      getList()
    } catch (e) {
      UiMessage.error(e?.message || '发布失败')
    }
  }).catch(() => { })
}

// ============ 废弃 ============
function handleAbandon(row) {
  UiMessageBox.confirm(`确定废弃记忆 #${row.id} 吗？废弃后不可恢复。`, '废弃确认', {
    confirmButtonText: '确定',
    cancelButtonText: '取消',
    type: 'warning'
  }).then(async () => {
    try {
      await abandonMemory(row.id)
      UiMessage.success('已废弃')
      loadStat()
      getList()
    } catch (e) {
      UiMessage.error(e?.message || '操作失败')
    }
  }).catch(() => { })
}

// ============ 浓缩 ============
function openCondense(row) {
  condenseForm.memoryId = row.id
  condenseForm.customTitle = row.autoTitle || ''
  condenseVisible.value = true
}

async function handleCondense() {
  condenseLoading.value = true
  try {
    await condenseMemory(condenseForm.memoryId, condenseForm.customTitle || undefined)
    UiMessage.success('凝聚完成')
    condenseVisible.value = false
    getList()
  } catch (e) {
    UiMessage.error(e?.message || '凝聚失败')
  } finally {
    condenseLoading.value = false
  }
}

// ============ 对话 ============
const TOOL_LABELS = {
  search_memories: '记忆',
  list_recent_memories: '近期记忆',
  search_ideas: '想法'
}

function toolLabel(name) {
  return TOOL_LABELS[name] || name
}

async function loadPersonas() {
  try {
    const res = await getAiPersonas()
    personaOptions.value = Array.isArray(res?.personas) ? res.personas : []
    activePersona.value = res?.activeCode || ''
  } catch {
    // 拦截器已统一提示
  }
}

async function handlePersonaChange(code) {
  if (personaSaving.value || code === activePersona.value) return
  personaSaving.value = true
  try {
    const res = await selectAiPersona(code)
    activePersona.value = res?.activeCode || code
    UiMessage.success('AI 性格已切换')
  } catch {
    // 拦截器已统一提示
  } finally {
    personaSaving.value = false
  }
}

function openChat(row) {
  chatVisible.value = true
  chatHistory.value = []
  chatForm.memoryId = row.id
  chatForm.content = ''
  void loadPersonas()
}

let chatAbort = null

function stopChatSend() {
  chatAbort?.abort()
}

async function handleChatSend() {
  if (!chatForm.content.trim() || chatSending.value) return
  chatSending.value = true
  const question = chatForm.content.trim()
  chatHistory.value.push({ role: 'me', content: question })
  chatHistory.value.push({
    role: 'ai',
    content: '',
    toolsUsed: [],
    relatedMemories: [],
    streaming: true
  })
  const aiIndex = chatHistory.value.length - 1
  chatForm.content = ''
  const controller = new AbortController()
  chatAbort = controller
  try {
    // SSE 流式：delta 实时追加，tool 事件展示检索行，done 返回最终 ChatReplyVo
    const res = await chatSendMemoryStream(
      { memoryId: chatForm.memoryId, content: question },
      {
        signal: controller.signal,
        onDelta: (text) => {
          const item = chatHistory.value[aiIndex]
          if (item) item.content += text
        },
        onTool: (trace) => {
          if (!trace?.ok || !trace.name) return
          const item = chatHistory.value[aiIndex]
          if (item && !item.toolsUsed.includes(trace.name)) item.toolsUsed.push(trace.name)
        }
      }
    )
    const item = chatHistory.value[aiIndex]
    if (item) {
      item.content = res?.reply || item.content || '(无回复)'
      item.toolsUsed = Array.isArray(res?.toolsUsed) ? res.toolsUsed : item.toolsUsed
      item.relatedMemories = Array.isArray(res?.relatedMemories) ? res.relatedMemories : []
      item.streaming = false
    }
  } catch (e) {
    if (e?.name === 'AbortError') {
      const item = chatHistory.value[aiIndex]
      if (item) {
        item.streaming = false
        if (!item.content) item.content = '（已停止生成）'
      }
    } else {
      chatHistory.value.splice(aiIndex, 1)
      if (chatHistory.value[aiIndex - 1]?.role === 'me') {
        chatHistory.value.splice(aiIndex - 1, 1)
      }
      chatForm.content = question
      UiMessage.error(e?.message || '发送失败')
    }
  } finally {
    chatAbort = null
    chatSending.value = false
  }
}

// ============ 情绪归并 ============
async function handleMergeEmotions() {
  mergingEmotion.value = true
  try {
    await mergeMemoryEmotions()
    UiMessage.success('已归并当前账号的情绪标签')
    loadEmotionStats()
    getList()
  } catch (e) {
    UiMessage.error(e?.message || '归并失败')
  } finally {
    mergingEmotion.value = false
  }
}

// ============ 展示辅助 ============
function getStatusType(status) {
  if (status === 3) return 'success'   // 已成念
  if (status === 4) return 'info'      // 已废弃
  if (status === 2) return 'warning'   // 对话中
  return 'primary'                     // 未开始(1)
}

function getStatusLabel(status) {
  if (status === 3) return '已成念'
  if (status === 4) return '已废弃'
  if (status === 2) return '对话中'
  if (status === 1) return '未开始'
  return '未知'
}

function getPrivacyType(privacy) {
  if (privacy === 0) return 'success'   // 公开
  if (privacy === 2) return 'info'      // 封存
  return 'warning'                     // 私密(1)
}

function getPrivacyLabel(privacy) {
  if (privacy === 0) return '公开'
  if (privacy === 2) return '封存'
  return '私密'
}

// ============ 隐私设置 ============
function openPrivacy(row) {
  privacyForm.memoryId = row.id
  privacyForm.privacy = row.privacy ?? 1
  privacyVisible.value = true
}

async function handleSetPrivacy() {
  const target = privacyForm.privacy
  // 设公开 = 立即发博客（D12）；封存 = 本人也需 PIN（D2）
  if (target === 0) {
    try {
      await UiMessageBox.confirm(
        '设为公开后会立即投影为博客公开文章，所有人可见。确定继续？',
        '公开确认',
        { confirmButtonText: '确认公开', cancelButtonText: '取消', type: 'warning' }
      )
    } catch (e) {
      return
    }
  }
  if (target === 2) {
    if (!pinStatus.value.hasPin) {
      UiMessage.warning('请先设置封存 PIN，否则封存后无法再查看')
      openPinSet()
      return
    }
    try {
      await UiMessageBox.confirm(
        '封存后本人也需要输入 PIN 才能查看，AI 永不召回。确定继续？',
        '封存确认',
        { confirmButtonText: '确认封存', cancelButtonText: '取消', type: 'warning' }
      )
    } catch (e) {
      return
    }
  }
  privacyLoading.value = true
  try {
    await setMemoryPrivacy(privacyForm.memoryId, target)
    UiMessage.success('隐私设置已更新')
    privacyVisible.value = false
    getList()
  } catch (e) {
    UiMessage.error(e?.message || '设置失败')
  } finally {
    privacyLoading.value = false
  }
}

// ============ 封存 PIN ============
async function loadPinStatus() {
  try {
    const res = await getMemoryPinStatus()
    pinStatus.value = res || { hasPin: false, locked: false, unlocked: false }
  } catch (e) {
    pinStatus.value = { hasPin: false, locked: false, unlocked: false }
  }
}

function openPinSet() {
  pinForm.pin = ''
  pinForm.confirm = ''
  pinSetVisible.value = true
}

async function handlePinSet() {
  const pin = String(pinForm.pin || '').trim()
  if (!/^\d{4,6}$/.test(pin)) {
    UiMessage.warning('PIN 需为 4~6 位数字')
    return
  }
  if (pin !== String(pinForm.confirm || '').trim()) {
    UiMessage.warning('两次输入的 PIN 不一致')
    return
  }
  pinSaving.value = true
  try {
    await setMemoryPin(pin)
    UiMessage.success('PIN 已保存，请重新解锁')
    // 换 PIN 会吊销旧令牌
    localStorage.removeItem('sealedToken')
    pinSetVisible.value = false
    await loadPinStatus()
    getList()
  } catch (e) {
    UiMessage.error(e?.message || '保存失败')
  } finally {
    pinSaving.value = false
  }
}

function openPinVerify() {
  verifyForm.pin = ''
  pinVerifyVisible.value = true
}

async function handlePinVerify() {
  const pin = String(verifyForm.pin || '').trim()
  if (!/^\d{4,6}$/.test(pin)) {
    UiMessage.warning('PIN 需为 4~6 位数字')
    return
  }
  pinVerifying.value = true
  try {
    const res = await verifyMemoryPin(pin)
    if (res?.token) {
      localStorage.setItem('sealedToken', res.token)
    }
    pinVerifyVisible.value = false
    UiMessage.success('已解锁，封存记忆现在可见')
    await loadPinStatus()
    getList()
  } catch (e) {
    UiMessage.error(e?.message || '解锁失败')
  } finally {
    pinVerifying.value = false
  }
}

// ============ 编辑记忆 ============
async function openEditDialog(row) {
  loadEmotionOptions()
  editForm.memoryId = row.id
  editForm.autoTitle = row.autoTitle || ''
  editForm.emotions = row.emotions ? String(row.emotions).split(',').map(s => s.trim()).filter(Boolean) : []
  editForm.finalDiary = ''
  // 尝试拉取详情正文
  try {
    const detail = await getMemoryDetail(row.id, true)
    editForm.finalDiary = detail?.note?.finalDiary || ''
  } catch (e) {
    editForm.finalDiary = ''
  }
  editVisible.value = true
}

async function loadEmotionOptions() {
  try {
    const res = await getMemoryEmotionStats(queryParams.userId || undefined, true)
    const list = Array.isArray(res) ? res : []
    const seen = new Set()
    const arr = list.map(i => i?.emotion).filter(e => e && !seen.has(e) && seen.add(e))
    const presets = ['松弛', '治愈', '疲惫', '开心', '平淡', '想念', '充实']
    presets.forEach(p => { if (!seen.has(p)) { seen.add(p); arr.push(p) } })
    emotionOptions.value = arr
  } catch (e) {
    emotionOptions.value = ['松弛', '治愈', '疲惫', '开心', '平淡', '想念', '充实']
  }
}

async function handleEditSave() {
  if (editForm.memoryId == null) return
  editSaving.value = true
  try {
    await updateMemory({
      memoryId: editForm.memoryId,
      autoTitle: editForm.autoTitle.trim() || undefined,
      emotions: editForm.emotions,
      finalDiary: editForm.finalDiary
    })
    UiMessage.success('已保存')
    editVisible.value = false
    getList()
  } catch (e) {
    UiMessage.error(e?.message || '保存失败')
  } finally {
    editSaving.value = false
  }
}

function formatDateTime(t) {
  if (!t) return '-'
  // 统一走 utils/format：无时区串按北京时间解释，带 Z 的 UTC 串也换算过来
  return formatDateTimeFromApi(t) || '-'
}

// 表格时间列格式化
const timeCell = (row, column, cellValue) => formatDateTime(cellValue)

// ============ 情绪统计 ============
async function loadEmotionStats() {
  try {
    const res = await getMemoryEmotionStats(queryParams.userId || undefined, true)
    emotionStats.value = Array.isArray(res) ? res : []
  } catch (e) {
    emotionStats.value = []
  }
}

// 管理员加载用户下拉
async function loadUsers() {
  if (!isAdmin) return
  try {
    const res = await getUserPage({ current: 1, size: 200, keyword: '' })
    userOptions.value = res?.records || []
  } catch (e) {
    userOptions.value = []
  }
}

onMounted(() => {
  loadPinStatus()
  loadStat()
  loadEmotionStats()
  loadUsers()
  getList()
})
</script>

<style lang="scss" scoped>
.memory-management {
  .section-card {
    background-color: var(--bg-elevated);
    border: 1px solid var(--border);
    padding: 16px;
    border-radius: 12px;
    margin-bottom: 16px;

    .section-header {
      display: flex;
      justify-content: space-between;
      align-items: center;
      margin-bottom: 16px;

      h3 {
        margin: 0;
        font-family: var(--font-display);
        font-size: 19px;
        font-weight: 600;
        line-height: 1.4;
      }
    }
  }

  .stat-grid {
    display: grid;
    grid-template-columns: repeat(4, 1fr);
    gap: 12px;

    .stat-item {
      background: var(--surface);
      border-radius: 10px;
      padding: 16px;
      text-align: center;

      .stat-value {
        font-size: 28px;
        font-weight: 600;
        line-height: 1.2;
        font-variant-numeric: tabular-nums;
        color: var(--accent-strong);

        &.stat-date {
          font-size: 14px;
          font-weight: 500;
          line-height: 28px;
        }
      }

      .stat-label {
        font-size: 12px;
        color: var(--text-muted);
        margin-top: 4px;
      }
    }
  }

  // 情绪锚点分布
  .emotion-block {
    margin-top: 16px;
    border-top: 1px solid var(--border-subtle);
    padding-top: 16px;

    .emotion-header {
      display: flex;
      align-items: center;
      justify-content: space-between;
      margin-bottom: 12px;

      .emotion-title {
        font-size: 14px;
        font-weight: 600;
        color: var(--text-primary);
      }
    }

    .emotion-tags {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;

      .emotion-tag {
        cursor: default;

        .emotion-count {
          font-size: 12px;
          opacity: 0.75;
          margin-left: 4px;
        }
      }
    }
  }

  .filter-bar {
    display: flex;
    gap: 8px;
    align-items: center;
    flex-wrap: wrap;
  }

  .pagination-container {
    margin-top: 16px;
    display: flex;
    justify-content: flex-end;
  }

  .text-secondary {
    color: var(--text-muted);
    font-size: 14px;
  }

  .tip {
    font-size: 12px;
    color: var(--text-muted);
    margin-bottom: 8px;
  }

  // 详情
  .detail-body {
    .detail-note {
      background: var(--surface);
      padding: 16px;
      border-radius: 10px;
      font-size: 14px;
      line-height: 1.6;
      margin-bottom: 16px;

      p {
        margin: 0;
      }
    }

    .detail-section {
      margin-bottom: 16px;

      h4 {
        margin: 0 0 8px;
        font-size: 14px;
        font-weight: 600;
        color: var(--text-secondary);
        border-left: 2px solid var(--accent);
        padding-left: 8px;
      }

      .diary-pre {
        max-height: 240px;
        overflow: auto;
        background: var(--bg);
        padding: 12px;
        border-radius: 10px;
        font-family: var(--font-body);
        font-size: 15px;
        line-height: 1.6;
        white-space: pre-wrap;
        word-break: break-word;
      }

      .opening-text {
        background: var(--surface);
        border-left: 2px solid var(--accent);
        color: var(--text-secondary);
        padding: 12px;
        border-radius: 0 10px 10px 0;
        font-size: 14px;
        line-height: 1.6;
        margin: 0;
      }
    }
  }

  .msg-item {
    display: flex;
    flex-direction: column;
    gap: 4px;
    padding: 8px 12px;
    margin-bottom: 8px;
    border-radius: 10px;
    font-size: 14px;
    line-height: 1.6;

    &.type-1 { background: var(--accent-soft); }
    &.type-2 { background: var(--surface); }
    &.type-3 { background: var(--surface); }

    .msg-img { line-height: 0; }
    .msg-time {
      font-size: 12px;
      color: var(--text-muted);
      font-variant-numeric: tabular-nums;
    }
  }

  // 对话
  .chat-box {
    .chat-persona-row {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px;
      margin-bottom: 12px;
      padding-bottom: 12px;
      border-bottom: 1px solid var(--border-subtle);
    }

    .chat-persona-label {
      font-size: 14px;
      font-weight: 500;
      color: var(--text-primary);
    }

    .chat-history {
      max-height: 360px;
      overflow: auto;
      margin-bottom: 16px;
    }

    .chat-msg {
      margin-bottom: 12px;

      .chat-role {
        font-size: 12px;
        color: var(--text-muted);
        margin-bottom: 4px;
      }

      .chat-content {
        background: var(--surface);
        padding: 8px 12px;
        border-radius: 10px;
        font-size: 15px;
        line-height: 1.6;
        white-space: pre-wrap;
        word-break: break-word;
      }

      &.me .chat-content {
        background: var(--accent-soft);
      }

      .chat-cursor {
        margin-left: 2px;
        color: var(--accent-strong);
        animation: chat-blink 1s steps(2, start) infinite;
      }

      .chat-tools {
        display: flex;
        flex-wrap: wrap;
        align-items: center;
        gap: 8px;
        margin-top: 8px;

        &__label {
          font-size: 12px;
          color: var(--text-muted);
        }
      }
    }

    .chat-input-bar {
      display: flex;
      gap: 8px;
      align-items: center;
      width: 100%;
    }

    .chat-content--streaming {
      background: transparent !important;
      padding: 0 !important;
    }

    .chat-tool-list {
      list-style: none;
      margin: 8px 0 0;
      padding: 0;
    }

    .chat-recalls {
      margin-top: 8px;
    }
  }
}
.pin-bar {
  margin-left: auto;
  display: flex;
  align-items: center;
  gap: 8px;
}

.pin-state {
  color: var(--text-muted);
  font-size: 12px;
  white-space: nowrap;

  &.is-unlocked {
    color: var(--success);
  }
}

.privacy-group {
  display: flex;
  flex-direction: column;
  gap: 8px;
}

@media (max-width: 900px) {
  .memory-management .stat-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 600px) {
  .memory-management .section-card {
    padding: 12px;
  }

  .memory-management .section-header {
    flex-wrap: wrap;
    gap: 8px;
    margin-bottom: 12px;
  }

  .memory-management .section-header h3 {
    white-space: nowrap;
  }

  .memory-management .section-header .header-actions {
    width: 100%;
  }

  .memory-management .section-header .header-actions .ui-btn {
    width: 100%;
  }

  .memory-management .section-header .header-actions .ui-upload {
    width: 100%;
  }

  .memory-management .stat-grid {
    gap: 8px;
  }

  .memory-management .stat-item {
    padding: 12px 8px;
  }

  .memory-management .stat-value {
    font-size: 21px;
  }

  .memory-management .stat-value.stat-date {
    font-size: 12px;
    line-height: 21px;
    word-break: break-all;
  }

  .memory-management .stat-label {
    font-size: 12px;
  }

  .memory-management .filter-bar {
    flex-direction: column;
    align-items: stretch;
  }

  .memory-management .filter-bar .ui-select,
  .memory-management .filter-bar .ui-input {
    width: 100% !important;
  }

  .memory-management .pin-bar {
    margin-left: 0;
    width: 100%;
    flex-wrap: wrap;
    justify-content: space-between;
  }

  .memory-management .emotion-header {
    align-items: flex-start;
    flex-wrap: wrap;
    gap: 8px;
  }

  .memory-management .pagination-container {
    justify-content: center;
  }

  .memory-management .chat-persona-row {
    flex-direction: column;
    align-items: stretch;
  }

  .memory-management .chat-persona-row .ui-select {
    width: 100% !important;
  }
}

@keyframes chat-blink {
  to {
    opacity: 0;
  }
}
</style>
