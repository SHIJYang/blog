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
      <div v-if="streamingReply || chatLoading" class="msg msg--ai">
        <div v-if="streamingReply" class="answer-card">
          <DawnStreamingAnswer
            :content="streamingReply"
            :streaming="sending"
            @stop="stopGeneration"
          />
          <ul v-if="liveTools.length" class="dawn-tool-list">
            <DawnToolCall
              v-for="tool in liveTools"
              :key="`${tool.name}-${tool.id}`"
              :name="tool.name"
              :detail="tool.name"
              :status="tool.status"
              :elapsed-ms="tool.elapsedMs"
            />
          </ul>
        </div>
        <div v-else class="bubble bubble--ai bubble--typing">
          <UiverseBouncingDots />
          <span>拾光正在温柔回应…</span>
        </div>
      </div>
      <template v-if="!streamingReply && liveTools.length">
        <div class="msg msg--ai">
          <ul class="dawn-tool-list">
            <DawnToolCall
              v-for="tool in liveTools"
              :key="`${tool.name}-${tool.id}`"
              :name="tool.name"
              :detail="tool.name"
              :status="tool.status"
              :elapsed-ms="tool.elapsedMs"
            />
          </ul>
        </div>
      </template>
      <DawnMemoryChips v-if="lastRecalls.length" :items="lastRecalls" />
      <DawnStarterChips
        v-if="!messages.length && !sending && !streamingReply"
        :items="starterItems"
        @pick="pickStarter"
      />
    </div>

    <!-- 输入区：DawnUI Prompt Composer -->
    <div class="chat-input">
      <input ref="chatImgInput" type="file" accept="image/*" class="sr-only" @change="handleChatImgChange" />
      <DawnPromptComposer
        v-model="inputText"
        :busy="sending"
        :disabled="sending || imgSending"
        :show-attach="true"
        placeholder="发消息…"
        @send="sendMessage"
        @stop="stopGeneration"
        @attach="chatImgInput?.click()"
      >
        <template #attach-icon><ImagePlus :size="18" /></template>
      </DawnPromptComposer>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, watch, nextTick } from 'vue'
import { UiMessage } from '@/components/ui/feedback'
import { ImagePlus } from 'lucide-vue-next'
import {
  getMemoryOpening,
  getMemoryDetail,
  chatSendMemoryStream,
  chatImgMemory
} from '@/api/memory'
import DawnPromptComposer from '@/components/dawn/DawnPromptComposer.vue'
import DawnStreamingAnswer from '@/components/dawn/DawnStreamingAnswer.vue'
import DawnToolCall from '@/components/dawn/DawnToolCall.vue'
import DawnMemoryChips from '@/components/dawn/DawnMemoryChips.vue'
import DawnStarterChips from '@/components/dawn/DawnStarterChips.vue'
import UiverseBouncingDots from '@/components/uiverse/UiverseBouncingDots.vue'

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
const streamingReply = ref('')
const chatImgInput = ref<HTMLInputElement | null>(null)
const imgSending = ref(false)

// DawnUI 组件状态：工具调用 / 记忆召回 / 开场建议
type LiveTool = { id: number; name: string; status: 'run' | 'done' | 'error'; elapsedMs: number }
const liveTools = ref<LiveTool[]>([])
const lastRecalls = ref<any[]>([])
const starterItems = [
  '帮我回忆这周记下的小事',
  '根据最近的记忆，说说我今天的心情',
  '随便聊聊，不急着给建议'
]
let activeController: AbortController | null = null
let toolSeq = 0

function pickStarter(text: string) {
  inputText.value = text
}

// 切换记忆时：重置对话 + 加载历史消息 + 拉开场白 + 滚动
watch(() => props.memoryId, async (id) => {
  if (id == null) return
  opening.value = ''
  messages.value = []
  streamingReply.value = ''
  chatLoading.value = false
  liveTools.value = []
  lastRecalls.value = []
  activeController?.abort()
  activeController = null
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

function stopGeneration() {
  activeController?.abort()
}

// 发送文字：DawnUI Prompt Composer + SSE 流式 + Tool Call 行
async function sendMessage() {
  const content = inputText.value.trim()
  if (!content || sending.value) return
  if (props.memoryId == null) return

  messages.value.push({ role: 'me', content })
  inputText.value = ''
  sending.value = true
  chatLoading.value = true
  streamingReply.value = ''
  liveTools.value = []
  lastRecalls.value = []
  const startedAt = Date.now()
  const controller = new AbortController()
  activeController = controller
  scrollToBottom()
  try {
    const res = await chatSendMemoryStream(
      { memoryId: props.memoryId, content },
      {
        signal: controller.signal,
        onDelta: (text) => {
          if (!text) return
          chatLoading.value = false
          streamingReply.value += text
          scrollToBottom()
        },
        onTool: (trace) => {
          if (!trace?.name) return
          const idx = liveTools.value.findIndex((t) => t.name === trace.name && t.status === 'run')
          const patch = {
            status: trace.ok ? ('done' as const) : ('error' as const),
            elapsedMs: Math.max(0, Date.now() - startedAt)
          }
          if (idx >= 0) {
            liveTools.value.splice(idx, 1, { ...liveTools.value[idx], ...patch })
          } else {
            liveTools.value.push({ id: ++toolSeq, name: trace.name, ...patch })
          }
        }
      }
    )
    const reply = (res as any)?.reply || streamingReply.value
    streamingReply.value = ''
    if (reply) messages.value.push({ role: 'ai', content: reply })
    lastRecalls.value = Array.isArray((res as any)?.relatedMemories)
      ? (res as any).relatedMemories
      : []
    emit('message-sent')
  } catch (e: any) {
    if (e?.name === 'AbortError') {
      const partial = streamingReply.value.trim()
      streamingReply.value = ''
      if (partial) messages.value.push({ role: 'ai', content: partial })
      UiMessage.info('已停止生成')
    } else {
      streamingReply.value = ''
      UiMessage.error(e?.message || '发送失败')
    }
  } finally {
    activeController = null
    sending.value = false
    chatLoading.value = false
    streamingReply.value = ''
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
    UiMessage.success('图片已发送')
    emit('message-sent')
  } catch (e: any) {
    UiMessage.error(e?.message || '图片发送失败')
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
  gap: 16px;
  padding: 16px 24px;
  border-bottom: 1px solid var(--border);
}

.chat-cover {
  width: 48px;
  height: 48px;
  flex-shrink: 0;
  object-fit: cover;
  border-radius: 6px;
  border: 1px solid var(--border);
  background: var(--surface);
}

.chat-head__meta {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;
}

.chat-title {
  margin: 0;
  font-family: var(--font-display);
  font-size: 19px;
  font-weight: 600;
  line-height: 1.4;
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
  gap: 16px;
  padding: 24px;
}

.msg {
  display: flex;
}

.msg--me {
  justify-content: flex-end;
}

.bubble {
  max-width: 78%;
  padding: 12px 16px;
  font-size: 15px;
  line-height: 1.6;
  white-space: pre-wrap;
  word-break: break-word;
}

.bubble--ai {
  color: var(--text-primary);
  background: var(--surface);
  border: 1px solid var(--border-subtle);
  border-radius: 12px 12px 12px 6px;
}

.bubble--me {
  color: var(--text-primary);
  background: #eedbb0;
  border: 1px solid var(--accent-medium);
  border-radius: 12px 12px 6px 12px;
}

.bubble--typing {
  display: flex;
  align-items: center;
  gap: 8px;
  color: var(--text-muted);
}

.answer-card {
  width: 100%;
  max-width: 100%;
  padding: 16px;
  border-radius: 12px;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
}

.dawn-tool-list {
  list-style: none;
  margin: 12px 0 0;
  padding: 0;
}

.stream-cursor {
  margin-left: 2px;
  color: var(--accent-strong);
  animation: stream-blink 1s steps(2, start) infinite;
}

@keyframes stream-blink {
  to {
    opacity: 0;
  }
}

.msg-img {
  display: block;
  max-width: 200px;
  max-height: 220px;
  margin-bottom: 8px;
  border-radius: 6px;
  object-fit: cover;
}

.chat-input {
  padding: 16px 24px;
  border-top: 1px solid var(--border);
  background: var(--bg-elevated);
}

@media (max-width: 640px) {
  .chat-head {
    padding: 16px;
  }

  .chat-messages {
    max-height: 46vh;
    min-height: 240px;
    padding: 16px;
  }

  .chat-input {
    padding: 12px 16px;
  }

  .bubble {
    max-width: 86%;
  }
}
</style>
