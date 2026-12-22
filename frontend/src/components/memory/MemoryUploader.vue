<template>
  <div
    class="memory-uploader"
    :class="{ dragging: isDragging, loading }"
    role="button"
    tabindex="0"
    :aria-busy="loading"
    aria-label="上传一张照片创建记忆"
    @click="triggerFileInput"
    @keydown.enter.prevent="triggerFileInput"
    @keydown.space.prevent="triggerFileInput"
    @dragover.prevent="isDragging = true"
    @dragleave.prevent="isDragging = false"
    @drop.prevent="handleDrop"
  >
    <input ref="fileInput" type="file" accept="image/*" class="sr-only" @change="handleFileChange" />
    <div v-if="loading" class="upload-status">
      <span class="upload-spinner" aria-hidden="true"></span>
      正在收纳这一刻…
    </div>
    <template v-else>
      <span class="upload-icon" aria-hidden="true">
        <ImagePlus :size="22" :stroke-width="1.6" />
      </span>
      <p class="upload-text">拖入或点击上传一张照片</p>
      <p class="upload-sub">拾光会为你记住这一刻</p>
    </template>
  </div>
</template>

<script setup lang="ts">
import { ref } from 'vue'
import { ElMessage } from 'element-plus'
import { ImagePlus } from 'lucide-vue-next'
import { createMemory } from '@/api/memory'

const emit = defineEmits<{
  (e: 'created', note: any): void
}>()

const fileInput = ref<HTMLInputElement | null>(null)
const isDragging = ref(false)
const loading = ref(false)

// 触发文件选择
function triggerFileInput() {
  if (loading.value) return
  fileInput.value?.click()
}

// 文件选择回调
function handleFileChange(e: Event) {
  const input = e.target as HTMLInputElement
  const file = input.files?.[0]
  if (file) performUpload(file)
  input.value = ''
}

// 拖拽上传
function handleDrop(e: DragEvent) {
  isDragging.value = false
  const file = e.dataTransfer?.files?.[0]
  if (file && file.type.startsWith('image/')) {
    performUpload(file)
  }
}

// 上传图片创建记忆
async function performUpload(file: File) {
  loading.value = true
  try {
    const note = await createMemory(file)
    ElMessage.success('时刻已收藏')
    emit('created', note)
  } catch (e: any) {
    ElMessage.error(e?.message || '上传失败')
  } finally {
    loading.value = false
  }
}
</script>

<style scoped lang="scss">
.memory-uploader {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 4px;
  padding: 24px 16px;
  text-align: center;
  background: var(--bg-elevated);
  border: 1px dashed var(--border);
  border-radius: 6px;
  cursor: pointer;
  transition: border-color 0.2s, background 0.2s, transform 0.2s var(--ease-out);
}

.memory-uploader:hover,
.memory-uploader:focus-visible {
  border-color: var(--accent);
  background: var(--bg-elevated);
}

.memory-uploader.dragging {
  border-color: var(--accent);
  border-style: solid;
  background: var(--accent-soft);
}

.memory-uploader.loading {
  cursor: progress;
}

.upload-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 40px;
  height: 40px;
  margin-bottom: 4px;
  color: var(--accent-strong);
  background: var(--accent-soft);
  border-radius: 50%;
}

.upload-text {
  margin: 0;
  font-family: var(--font-body);
  font-size: 0.94rem;
  font-weight: 600;
  color: var(--text-primary);
}

.upload-sub {
  margin: 0;
  font-size: 12px;
  color: var(--text-muted);
}

.upload-status {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  padding: 8px 0;
  font-size: 13px;
  color: var(--accent-strong);
}

.upload-spinner {
  width: 14px;
  height: 14px;
  border: 2px solid var(--accent-medium);
  border-top-color: var(--accent);
  border-radius: 50%;
  animation: spin 0.7s linear infinite;
}

@keyframes spin {
  to {
    transform: rotate(360deg);
  }
}
</style>
