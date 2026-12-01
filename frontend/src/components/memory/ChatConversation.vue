<!--
  记忆功能组件 3：ChatConversation
  - 与当前选中的记忆对话
  - 功能：AI 开场白 + 消息列表 + 文字发送 + 图片发送
  父层传入 memoryId / cover / title / emotions；对话状态经内存维护，父层只需传 memoryId。
-->
<template>
  <div class="chat-conversation" v-if="memoryId">
    <!-- 当前记忆头 -->
    <div class="chat-header">
      <el-image v-if="cover" :src="cover" fit="cover" class="header-cover" />
      <div class="header-meta">
        <span class="header-title">{{ title || '我的记忆' }}</span>
        <span v-if="emotions" class="header-emotions">情绪：{{ emotions }}</span>
      </div>
    </div>

    <!-- 消息列表 -->
    <div ref="msgBox" class="chat-messages">
      <div v-if="opening" class="msg msg-ai">
        <div class="msg-bubble ai">{{ opening }}</div>
      </div>
      <div v-for="(msg, i) in messages" :key="i" class="msg" :class="msg.role === 'ai' ? 'msg-ai' : 'msg-me'">
        <div class="msg-bubble" :class="msg.role">
          <el-image v-if="msg.type === 3 && msg.imgUrl" :src="msg.imgUrl" fit="cover" style="max-width:180px; border-radius:6px;" :preview-src-list="[msg.imgUrl]" />
          <span v-if="msg.content">{{ msg.content }}</span>
        </div>
      </div>
      <div v-if="chatLoading" class="msg msg-ai">
        <div class="msg-bubble ai typing">拾光正在温柔回应…</div>
      </div>
    </div>

    <!-- 输入区（含发图） -->
    <div class="chat-input-area">
      <div class="input-row">
        <input ref="chatImgInput" type="file" accept="image/*" style="display:none" @change="handleChatImgChange" />
        <el-button :loading="imgSending" @click="chatImgInput?.click()">发图</el-button>
        <el-input v-model="inputText" placeholder="说点什么，或只是安静待着…" @keyup.enter="sendMessage" />
        <el-button type="primary" :loading="sending" @click="sendMessage">发送</el-button>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, watch, nextTick } from 'vue'
import { ElMessage } from 'element-plus'
import {
  getMemoryOpening,
  getMemoryDetail,
  chatSendMemory,
  chatImgMemory
} from '@/api/memory'

const props = defineProps<{
  memoryId: number | null
  cover?: string
  title?: string
  emotions?: string
}>()

const emit = defineEmits<{ (e: 'message-sent'): void }>()

// 当前记忆信息（切换时重置）
const opening = ref('')
const messages = ref<{ role: string; content: string; type?: number; imgUrl?: string }[]>([])
const msgBox = ref<HTMLElement | null>(null)

// 输入态
const inputText = ref('')
const sending = ref(false)
const chatLoading = ref(false)
const chatImgInput = ref<HTMLInputElement | null>(null)
const imgSending = ref(false)

// 切换记忆时：重置对话 + 加载历史消息 + 拉开场白 + 滚动
watch(() => props.memoryId, async (id) => {
  if (id == null) return
  opening.value = ''
  messages.value = []
  // 1) 加载历史对话（memory_message 已入库的记录）
  try {
    const detail = await getMemoryDetail(id)
    const history: any[] = (detail as any)?.messages || []
    history.forEach((m) => {
      // msgType: 1-用户文字 2-AI文字 3-用户图片
      messages.value.push({
        role: m?.msgType === 2 ? 'ai' : 'me',
        type: m?.msgType,
        content: m?.content || (m?.msgType === 3 ? '(图片)' : ''),
        imgUrl: m?.imgUrl || ''
      })
    })
  } catch (e) { /* 历史加载失败不阻断 */ }
  // 2) AI 开场白
  try { const o = await getMemoryOpening(id); opening.value = (o as any)?.opening || '' } catch { opening.value = '' }
  scrollToBottom()
}, { immediate: true })

async function scrollToBottom() {
  await nextTick()
  msgBox.value?.scrollTo({ top: msgBox.value.scrollHeight, behavior: 'smooth' })
}

// 发送文字
async function sendMessage() {
  const content = inputText.value.trim()
  if (!content) return
  if (props.memoryId == null) return

  messages.value.push({ role: 'me', content })
  inputText.value = ''
  sending.value = true
  chatLoading.value = true
  scrollToBottom()
  try {
    const res = await chatSendMemory({
      memoryId: props.memoryId,
      content
    })
    messages.value.push({ role: 'ai', content: (res as any)?.reply || '' })
    emit('message-sent')
  } catch (e: any) {
    ElMessage.error(e?.message || '发送失败')
  } finally {
    sending.value = false
    chatLoading.value = false
    scrollToBottom()
  }
}

// 发送图片
function handleChatImgChange(e: Event) {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  if (file && props.memoryId != null) sendImage(file)
  input.value = ''
}

async function sendImage(file: File) {
  imgSending.value = true
  try {
    await chatImgMemory(props.memoryId as number, file)
    messages.value.push({ role: 'me', content: '(发送了一张图片)' })
    ElMessage.success('图片已发送')
    emit('message-sent')
  } catch (e: any) {
    ElMessage.error(e?.message || '图片发送失败')
  } finally {
    imgSending.value = false
  }
}
</script>

<style scoped lang="scss">
.chat-conversation {
  display: flex;
  flex-direction: column;
  height: 100%;

  .chat-header {
    display: flex; gap: 12px; align-items: center; padding: 14px 18px; border-bottom: 1px solid #f1f5f9;
    .header-cover { width: 48px; height: 48px; border-radius: 8px; }
    .header-meta {
      display: flex; flex-direction: column;
      .header-title { font-size: 1rem; font-weight: 600; color: #1e293b; }
      .header-emotions { font-size: 0.75rem; color: #2563eb; margin-top: 2px; }
    }
  }

  .chat-messages { flex: 1; overflow-y: auto; padding: 18px; min-height: 360px; max-height: 52vh; }

  .chat-input-area { border-top: 1px solid #f1f5f9; padding: 12px 18px;
    .input-row { display: flex; gap: 8px; }
  }
}

.msg { display: flex; margin-bottom: 12px;
  &.msg-me { justify-content: flex-end; }
  .msg-bubble {
    max-width: 78%; padding: 10px 14px; border-radius: 14px; font-size: 0.9rem;
    line-height: 1.55; white-space: pre-wrap; word-break: break-word;
    &.me { background: #2563eb; color: #fff; border-bottom-right-radius: 4px; }
    &.ai { background: #f1f5f9; color: #334155; border-bottom-left-radius: 4px; }
    &.typing { color: #94a3b8; }
  }
}
</style>
