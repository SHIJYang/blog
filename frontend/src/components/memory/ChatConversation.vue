<template>
  <div v-if="memoryId" class="chat">
    <!-- 当前记忆头 -->
    <header class="chat-head">
      <img v-if="cover" :src="cover" class="chat-cover" alt="" />
      <div class="chat-head__meta">
        <h2 class="chat-title">{{ title || '我的记忆' }}</h2>
        <p v-if="emotions" class="chat-emotions">情绪 · {{ emotions }}</p>
      </div>
    </header>

    <!-- 消息列表 -->
    <div ref="msgBox" class="chat-messages" aria-live="polite">
      <div v-if="opening" class="msg msg--ai">
        <div class="bubble bubble--ai">{{ opening }}</div>
      </div>
      <div
        v-for="(msg, i) in messages"
        :key="i"
        class="msg"
        :class="msg.role === 'ai' ? 'msg--ai' : 'msg--me'"
      >
        <div class="bubble" :class="msg.role === 'ai' ? 'bubble--ai' : 'bubble--me'">
          <img
            v-if="msg.type === 3 && msg.imgUrl"
            :src="msg.imgUrl"
            class="msg-img"
            alt="对话图片"
            loading="lazy"
          />
          <span v-if="msg.content">{{ msg.content }}</span>
        </div>
      </div>
      <div v-if="chatLoading" class="msg msg--ai">
        <div class="bubble bubble--ai bubble--typing">拾光正在温柔回应…</div>
      </div>
    </div>

    <!-- 输入区（含发图） -->
    <form class="chat-input" @submit.prevent="sendMessage">
      <input ref="chatImgInput" type="file" accept="image/*" class="sr-only" @change="handleChatImgChange" />
      <button
        type="button"
        class="attach-btn"
        :disabled="imgSending"
        aria-label="发送图片"
        title="发送图片"
        @click="chatImgInput?.click()"
      >
        <ImagePlus :size="18" />
      </button>
      <input
        v-model="inputText"
        class="chat-text"
        type="text"
        placeholder="说点什么，或只是安静待着…"
        aria-label="输入消息"
        :disabled="sending"
      />
      <button type="submit" class="send-btn" :disabled="sending || !inputText.trim()">
        {{ sending ? '发送中…' : '发送' }}
      </button>
    </form>
  </div>
</template>

<script setup lang="ts">
import { ref, watch, nextTick } from 'vue'
import { ElMessage } from 'element-plus'
import { ImagePlus } from 'lucide-vue-next'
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

// 输入区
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
        content: m?.content || (m?.msgType === 3 && !m?.imgUrl ? '(图片)' : ''),
        imgUrl: m?.imgUrl || ''
      })
    })
  } catch (e) { /* 历史加载失败不阻塞 */ }
  // 2) AI 开场白
  try {
    const o = await getMemoryOpening(id)
    opening.value = (o as any)?.opening || ''
  } catch {
    opening.value = ''
  }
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
.chat {
  display: flex;
  flex-direction: column;
  height: 100%;
  min-height: 0;
}

.chat-head {
  display: flex;
  align-items: center;
  gap: 14px;
  padding: 16px 20px;
  border-bottom: 1px solid var(--border);
}

.chat-cover {
  width: 52px;
  height: 52px;
  flex-shrink: 0;
  object-fit: cover;
  border-radius: 4px;
  border: 1px solid var(--border);
  background: var(--surface);
}

.chat-head__meta {
  display: flex;
  flex-direction: column;
  gap: 3px;
  min-width: 0;
}

.chat-title {
  margin: 0;
  font-family: var(--font-display);
  font-size: 1.15rem;
  font-weight: 600;
  letter-spacing: -0.01em;
  color: var(--text-primary);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.chat-emotions {
  margin: 0;
  font-family: var(--font-ui);
  font-size: 12px;
  color: var(--accent-strong);
}

.chat-messages {
  flex: 1;
  min-height: 320px;
  max-height: 54vh;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 14px;
  padding: 22px 20px;
}

.msg {
  display: flex;
}

.msg--me {
  justify-content: flex-end;
}

.bubble {
  max-width: 78%;
  padding: 10px 14px;
  font-size: 0.93rem;
  line-height: 1.75;
  white-space: pre-wrap;
  word-break: break-word;
}

.bubble--ai {
  color: var(--text-primary);
  background: var(--surface);
  border: 1px solid var(--border-subtle);
  border-radius: 12px 12px 12px 2px;
}

.bubble--me {
  color: #fbf8f1;
  background: var(--ink);
  border-radius: 12px 12px 2px 12px;
}

.bubble--typing {
  color: var(--text-muted);
}

.msg-img {
  display: block;
  max-width: 200px;
  max-height: 220px;
  margin-bottom: 6px;
  border-radius: 4px;
  object-fit: cover;
}

.chat-input {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 12px 16px;
  border-top: 1px solid var(--border);
  background: var(--bg-elevated);
  border-radius: 0 0 14px 14px;
}

.attach-btn {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 40px;
  height: 40px;
  flex-shrink: 0;
  color: var(--text-secondary);
  background: transparent;
  border: 1px solid var(--border);
  border-radius: 2px;
  cursor: pointer;
  transition: color 0.2s, border-color 0.2s;
}

.attach-btn:hover:not(:disabled) {
  color: var(--accent-strong);
  border-color: var(--accent-medium);
}

.attach-btn:disabled {
  opacity: 0.45;
  cursor: not-allowed;
}

.chat-text {
  flex: 1;
  min-width: 0;
  height: 40px;
  padding: 0 12px;
  font-size: 14px;
  color: var(--text-primary);
  background: var(--bg);
  border: 1px solid var(--border);
  border-radius: 2px;
  outline: none;
  transition: border-color 0.2s;
}

.chat-text::placeholder {
  color: var(--text-muted);
}

.chat-text:focus {
  border-color: var(--accent);
}

.send-btn {
  flex-shrink: 0;
  height: 40px;
  padding: 0 18px;
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 600;
  color: #fbf8f1;
  background: var(--ink);
  border: none;
  border-radius: 2px;
  cursor: pointer;
  transition: background 0.2s;
}

.send-btn:hover:not(:disabled) {
  background: var(--ink-hover);
}

.send-btn:disabled {
  opacity: 0.4;
  cursor: not-allowed;
}

@media (max-width: 640px) {
  .chat-messages {
    max-height: 46vh;
    min-height: 240px;
    padding: 16px 14px;
  }

  .bubble {
    max-width: 86%;
  }
}
</style>
