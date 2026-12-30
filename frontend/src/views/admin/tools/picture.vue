<template>
  <div class="image-uploader">
    <div class="drop-area" :class="{ dragging: isDragging }" @dragover.prevent="isDragging = true"
      @dragleave.prevent="isDragging = false" @drop.prevent="handleDrop" @click="triggerFileInput">
      <input type="file" ref="fileInput" accept="image/*" @change="handleFileChange" style="display: none;" />
      <div v-if="loading" class="status">上传中...</div>
      <div v-else class="status">
        <p><span>点击</span>或拖拽上传图片</p>
      </div>
    </div>

    <!-- 是否私有 -->
    <div class="privacy-row">
      <UiRadioGroup v-model="isPrivate">
        <UiRadio :value="0">公开</UiRadio>
        <UiRadio :value="1">私有</UiRadio>
      </UiRadioGroup>
    </div>

    <!-- 上传成功显示 URL -->
    <div v-if="uploadedUrl" class="upload-result">
      <p>上传成功：</p>
      <div v-if="uploadedThumb" class="thumb-preview">
        <img :src="uploadedThumb" alt="缩略图" />
        <span>缩略图</span>
      </div>
      <div class="url-box">
        <UiInput :model-value="uploadedUrl" readonly />
        <UiverseCtaButton @click="copyToClipboard">复制</UiverseCtaButton>
      </div>
    </div>

    <!-- 错误信息 -->
    <div v-if="errorMessage" class="error-msg">
      {{ errorMessage }}
    </div>
  </div>
</template>

<script setup>
import { ref } from 'vue';
import { UiMessage } from '@/components/ui/feedback';
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue';
import { uploadImage } from '@/api/upload';

const fileInput = ref(null);
const loading = ref(false);
const isDragging = ref(false);
const uploadedUrl = ref('');
const uploadedThumb = ref('');
const errorMessage = ref('');
const isPrivate = ref(0);

function triggerFileInput() {
  fileInput.value.click();
}

function handleFileChange(e) {
  const file = e.target.files[0];
  if (file) performUpload(file);
}

function handleDrop(e) {
  isDragging.value = false;
  const file = e.dataTransfer.files[0];
  if (file && file.type.startsWith('image/')) {
    performUpload(file);
  }
}

// 从后端返回的 ResultObject.data 中提取图片 URL（兼容多种返回形态）
function extractUrl(data) {
  if (!data) return '';
  if (typeof data === 'string') return data;                 // 直接返回 URL
  if (typeof data.url === 'string') return data.url;         // { url }
  if (data.data && typeof data.data.url === 'string') return data.data.url; // { data: { url } }
  if (typeof data.path === 'string') return data.path;       // { path }
  return '';
}

// 提取缩略图 URL
function extractThumb(data) {
  if (!data) return '';
  if (typeof data.thumbnail_url === 'string') return data.thumbnail_url;
  if (data.data && typeof data.data.thumbnail_url === 'string') return data.data.thumbnail_url;
  if (data.data?.links && typeof data.data.links.thumbnail_url === 'string') return data.data.links.thumbnail_url;
  return '';
}

// 执行上传（走后端 /api/upload/image）
async function performUpload(file) {
  if (!file) return;

  loading.value = true;
  errorMessage.value = '';
  uploadedUrl.value = '';
  uploadedThumb.value = '';

  try {
    const res = await uploadImage(file, isPrivate.value)
    const url = extractUrl(res)
    if (url) {
      uploadedUrl.value = url
      uploadedThumb.value = extractThumb(res)
    } else {
      errorMessage.value = '上传成功但未返回图片地址，请检查后端接口返回格式'
    }
  } catch (error) {
    errorMessage.value = error?.message || '上传失败，请稍后重试';
    console.error(error);
  } finally {
    loading.value = false;
  }
}

// 复制链接方法（包含现代 API 兼容处理）
async function copyToClipboard() {
  const text = uploadedUrl.value
  if (!text) return
  try {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      await navigator.clipboard.writeText(text)
    } else {
      const ta = document.createElement('textarea')
      ta.value = text
      ta.style.position = 'fixed'
      ta.style.opacity = '0'
      document.body.appendChild(ta)
      ta.select()
      document.execCommand('copy')
      ta.remove()
    }
    UiMessage.success('链接已复制到剪贴板')
  } catch (err) {
    UiMessage.error('复制失败，请手动选择复制')
  }
}
</script>

<style scoped>
.image-uploader {
  max-width: 560px;
  margin: 20px auto;
  font-family: var(--font-ui);
}

.drop-area {
  border: 2px dashed var(--border);
  border-radius: 14px;
  padding: 40px 20px;
  text-align: center;
  cursor: pointer;
  background-color: var(--bg-elevated);
  transition: background-color 0.2s, border-color 0.2s;
}

.drop-area:hover {
  border-color: var(--accent-medium);
}

.status p {
  margin: 0;
  color: var(--text-secondary);
  font-size: 14px;
}

.drop-area.dragging {
  border-color: var(--accent-strong);
  background-color: var(--accent-soft);
}

.drop-area span {
  color: var(--accent-strong);
}

.tip {
  font-size: 12px;
  color: var(--text-muted);
  margin-top: 8px;
}

.privacy-row {
  margin-top: 16px;
  display: flex;
  justify-content: center;
}

.upload-result {
  margin-top: 20px;
}

.thumb-preview {
  display: flex;
  align-items: center;
  gap: 10px;
  margin-bottom: 10px;

  img {
    max-width: 120px;
    border-radius: 6px;
    border: 1px solid var(--border);
  }

  span {
    font-size: 12px;
    color: var(--text-muted);
  }
}

.url-box {
  display: flex;
  align-items: center;
  gap: 10px;
}

.url-box .ui-input {
  flex: 1;
}

.error-msg {
  margin-top: 15px;
  color: var(--danger);
  font-size: 14px;
}
</style>
