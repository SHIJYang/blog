<template>
  <div class="aieditor-container">
    <div ref="editorRef" class="aieditor-mount"></div>
  </div>
</template>

<script setup>
import { ref, onMounted, onUnmounted, watch } from 'vue'
import { AiEditor } from 'aieditor'
import 'aieditor/dist/style.css'

const props = defineProps({
  modelValue: {
    type: String,
    default: ''
  },
  placeholder: {
    type: String,
    default: '开始你的创作…'
  },
  height: {
    type: String,
    default: '100%'
  }
})

const emit = defineEmits(['update:modelValue'])

const editorRef = ref(null)
let aiEditor = null

const AI_EDITOR_URL = '/api/ai/editor'

/**
 * 编辑器 AI 统一走后端代理 `/api/ai/editor`：
 * 浏览器不再持有供应商 API Key，也不直连外部模型地址；未登录时编辑器仍可正常写作。
 */
function buildAiConfig(token) {
  return {
    models: {
      custom: {
        url: AI_EDITOR_URL,

        headers: () => ({
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${token}`
        }),

        // 只发送用户消息：system 提示词由后端按 AI 中心的 Skill 配置注入
        wrapPayload: (message) => {
          return JSON.stringify({
            stream: true,
            temperature: 0.7,
            max_tokens: 4096,
            messages: [
              {
                role: 'user',
                content: typeof message === 'string' ? message : String(message ?? '')
              }
            ]
          })
        },

        // 解析 OpenAI 兼容 SSE 流式数据
        parseMessage: (message) => {
          if (typeof message === 'string' && message.trim() === '[DONE]') {
            return { role: 'assistant', content: '', index: 0, status: 2 }
          }

          try {
            const data = typeof message === 'string' ? JSON.parse(message) : message
            const choice = data.choices?.[0]
            if (!choice) {
              return { role: 'assistant', content: '', index: 0, status: 1 }
            }

            const content = choice.delta?.content || ''
            const isFinish = choice.finish_reason === 'stop'

            return {
              role: 'assistant',
              content,
              index: choice.index ?? 0,
              status: isFinish ? 2 : 1
            }
          } catch {
            return {
              role: 'assistant',
              content: typeof message === 'string' ? message : '',
              index: 0,
              status: 1
            }
          }
        }
      }
    }
  }
}

onMounted(() => {
  const token = localStorage.getItem('token') || ''
  aiEditor = new AiEditor({
    element: editorRef.value,
    placeholder: props.placeholder,
    content: props.modelValue,
    height: props.height,
    onChange: (editor) => {
      emit('update:modelValue', editor.getHtml())
    },
    ...(token ? { ai: buildAiConfig(token) } : {})
  })
})

onUnmounted(() => {
  aiEditor?.destroy()
  aiEditor = null
})

watch(
  () => props.modelValue,
  (newVal) => {
    if (aiEditor && newVal !== aiEditor.getHtml()) {
      aiEditor.setContent(newVal || '')
    }
  }
)

defineExpose({
  getHtml: () => aiEditor?.getHtml() || '',
  getText: () => aiEditor?.getText() || '',
  getJson: () => aiEditor?.getJSON() || null,
  setContent: (content) => aiEditor?.setContent(content || ''),
  clear: () => aiEditor?.clear(),
  focus: () => aiEditor?.focus(),
  insertHtml: (html) => aiEditor?.insertHtml(html),
  getAiEditor: () => aiEditor
})
</script>

<style scoped lang="scss">
.aieditor-container {
  width: 100%;
  height: 100%;

  .aieditor-mount {
    width: 100%;
    height: 100%;
  }

  :deep(.aie-container) {
    border: none !important;
    border-radius: 0 !important;
    background-color: var(--bg-elevated);

    .aie-toolbar {
      border-bottom: 1px solid var(--border-subtle);
      border-radius: 0;
      background-color: var(--surface);
    }

    .aie-content {
      padding: 16px 24px;
      font-size: 15px;
      line-height: 1.8;
      color: var(--text-primary);
      min-height: 400px;

      p {
        margin-bottom: 0.75em;
      }

      h1,
      h2,
      h3,
      h4 {
        color: var(--text-primary);
        font-weight: 700;
        margin-top: 1.5em;
        margin-bottom: 0.5em;
      }

      blockquote {
        border-left: 3px solid var(--border);
        padding-left: 16px;
        color: var(--text-secondary);
        font-style: italic;
      }

      code {
        background-color: var(--surface);
        padding: 2px 6px;
        border-radius: 4px;
        font-size: 0.9em;
      }

      pre {
        background-color: #1d1b18;
        color: #e8e2d6;
        border-radius: 6px;
        padding: 16px;
        overflow-x: auto;
      }

      img {
        max-width: 100%;
        border-radius: 6px;
      }
    }
  }
}
</style>
