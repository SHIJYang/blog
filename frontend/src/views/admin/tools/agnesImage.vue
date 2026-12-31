<template>
  <div class="agnes-image">
    <!-- 生成参数 -->
    <UiCard class="section-card" shadow="never">
      <template #header><span>生成参数</span></template>
      <UiForm label-width="110px" label-position="left">
        <UiFormItem label="生成模式">
          <UiRadioGroup v-model="mode" @change="onModeChange">
            <UiRadio value="t2i">文生图</UiRadio>
            <UiRadio value="i2i">图生图</UiRadio>
          </UiRadioGroup>
        </UiFormItem>

        <template v-if="mode === 't2i'">
          <UiFormItem label="提示词">
            <UiInput v-model="prompt" type="textarea" :rows="5" placeholder="描述画面" />
          </UiFormItem>
        </template>

        <template v-else>
          <UiFormItem label="提示词">
            <UiInput v-model="prompt" type="textarea" :rows="3" placeholder="编辑指令" />
          </UiFormItem>
          <UiFormItem label="输入图片">
            <div class="image-list">
              <div v-for="(img, i) in imageUrlsInput" :key="i" class="image-row">
                <UiInput v-model="imageUrlsInput[i]" placeholder="图片 URL 或 Base64" />
                <UiButton v-if="imageUrlsInput.length > 1" type="danger" circle @click="imageUrlsInput.splice(i, 1)">
                  <UiIcon><Delete /></UiIcon>
                </UiButton>
              </div>
              <UiButton type="primary" plain @click="imageUrlsInput.push('')">添加图片</UiButton>
            </div>
          </UiFormItem>
        </template>

        <UiFormItem label="尺寸档位">
          <UiSelect v-model="size" style="width: 120px" @change="onSizeChange">
            <UiOption label="1K (推荐)" value="1K" />
            <UiOption label="2K" value="2K" />
            <UiOption label="3K" value="3K" />
            <UiOption label="4K" value="4K" />
            <UiOption label="1024x1024" value="1024x1024" />
            <UiOption label="1024x1792" value="1024x1792" />
            <UiOption label="1792x1024" value="1792x1024" />
          </UiSelect>
        </UiFormItem>

        <UiFormItem label="宽高比" v-if="['1K', '2K', '3K', '4K'].includes(size)">
          <UiSelect v-model="ratio" style="width: 120px">
            <UiOption label="1:1 方形" value="1:1" />
            <UiOption label="3:4 竖版" value="3:4" />
            <UiOption label="4:3 横版" value="4:3" />
            <UiOption label="9:16 竖版长" value="9:16" />
            <UiOption label="16:9 横版长" value="16:9" />
            <UiOption label="2:3" value="2:3" />
            <UiOption label="3:2" value="3:2" />
            <UiOption label="21:9 超宽" value="21:9" />
          </UiSelect>
        </UiFormItem>

        <UiFormItem label="返回格式">
          <UiRadioGroup v-model="responseFormat">
            <UiRadio value="url">URL</UiRadio>
            <UiRadio value="b64_json">Base64</UiRadio>
          </UiRadioGroup>
        </UiFormItem>

        <UiFormItem label="负向提示词">
          <UiInput v-model="negativePrompt" type="textarea" :rows="2"
            placeholder="可选" />
        </UiFormItem>
      </UiForm>

      <div class="action-row">
        <UiverseCtaButton :loading="creating" :disabled="!canCreate" @click="createTask">
          <ImagePlus v-if="!creating" :size="18" />
          {{ creating ? '生成中…' : '创建生成任务' }}
        </UiverseCtaButton>
        <UiButton size="large" @click="resetForm">重置</UiButton>
      </div>
    </UiCard>

    <!-- 任务与结果 -->
    <UiCard class="section-card" shadow="never">
      <template #header><span>任务与结果</span></template>
      <div v-if="task" class="task-info">
        <div class="task-status">
          <UiTag :type="statusTagType" size="large">{{ task.status }}</UiTag>
          <span class="task-id">request_id: {{ task.id }}</span>
        </div>

        <div v-if="task.status === 'pending' || task.status === 'in_progress'" class="progress-bar">
          <UiButton type="primary" plain :loading="polling" @click="refreshCurrent">刷新状态</UiButton>
        </div>

        <div v-if="task.status === 'completed' && imageUrls.length" class="image-result">
          <div class="image-grid">
            <div v-for="(item, i) in imageUrls" :key="i" class="image-item">
              <img v-if="getImageSrc(item)" :src="getImageSrc(item)" :alt="`生成图片 ${i + 1}`" 
                class="result-image" @click="previewImage(item)" />
              <div v-else class="image-placeholder">加载中...</div>
              <div class="image-actions">
                <UiButton size="small" @click="downloadImage(item, i)">下载</UiButton>
                <UiButton size="small" :disabled="!item.url" @click="copyImageUrl(item)">复制链接</UiButton>
              </div>
            </div>
          </div>
        </div>

        <UiAlert v-if="task.status === 'failed'" type="error"
          :title="task.error?.message || '生成失败'" show-icon :closable="false" />
      </div>
      <UiEmpty v-else description="暂无任务" />
    </UiCard>

    <!-- 历史任务 -->
    <UiCard v-if="history.length" class="section-card" shadow="never">
      <template #header><span>历史任务</span></template>
      <UiTable :data="history" size="small">
        <UiTableColumn prop="created_at" label="创建时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </UiTableColumn>
        <UiTableColumn prop="mode" label="模式" width="80" />
        <UiTableColumn prop="status" label="状态" width="100">
          <template #default="{ row }">
            <UiTag :type="row.status === 'completed' ? 'success' : row.status === 'failed' ? 'danger' : 'info'">
              {{ row.status }}
            </UiTag>
          </template>
        </UiTableColumn>
        <UiTableColumn prop="prompt" label="提示词" show-overflow-tooltip />
        <UiTableColumn label="操作" width="140">
          <template #default="{ row }">
            <UiButton v-if="row.status === 'completed' && row.imageUrls?.length" link type="primary" 
              @click="playHistory(row)">查看</UiButton>
            <UiButton v-else-if="['pending', 'in_progress'].includes(row.status)" link type="primary" 
              @click="refreshHistory(row)">刷新</UiButton>
          </template>
        </UiTableColumn>
      </UiTable>
    </UiCard>
  </div>
</template>

<script setup>
import { ref, computed, onUnmounted } from 'vue';
import { UiMessage } from '@/components/ui/feedback';
import { Delete } from '@/components/ui/icons';
import { ImagePlus } from 'lucide-vue-next';
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue';
import { createAgnesImage, getAgnesImage, fetchAgnesMedia } from '@/api/agnes';

// 清理旧版纯前端直连时遗留在浏览器里的 API Key
localStorage.removeItem('agnes_api_key');

const mode = ref('t2i');
const prompt = ref('');
const imageUrlsInput = ref(['']);
const size = ref('1K');
const ratio = ref('1:1');
const responseFormat = ref('b64_json');
const negativePrompt = ref('');

const creating = ref(false);
const polling = ref(false);
const task = ref(null);
const imageUrls = ref([]);
const history = ref([]);

const canCreate = computed(() => {
  if (!prompt.value.trim()) return false;
  if (mode.value === 'i2i' && imageUrlsInput.value.every(u => !u.trim())) return false;
  return true;
});

const statusTagType = computed(() => {
  const map = { completed: 'success', failed: 'danger', in_progress: 'warning', pending: 'info' };
  return map[task.value?.status] || 'info';
});

function onModeChange() {
  if (mode.value === 'i2i' && imageUrlsInput.value.length < 1) {
    imageUrlsInput.value = [''];
  }
}

function onSizeChange() {
  if (['1K', '2K', '3K', '4K'].includes(size.value)) ratio.value = '1:1';
}

function resetForm() {
  stopPolling();
  mode.value = 't2i';
  prompt.value = '';
  imageUrlsInput.value = [''];
  size.value = '1K';
  ratio.value = '1:1';
  responseFormat.value = 'b64_json';
  negativePrompt.value = '';
  task.value = null;
  imageUrls.value = [];
}

function buildPayload() {
  const payload = { prompt: prompt.value.trim(), size: size.value };
  if (mode.value === 'i2i') {
    const images = imageUrlsInput.value.map(u => u.trim()).filter(Boolean);
    if (images.length > 0) payload.image = images;
  }
  if (['1K', '2K', '3K', '4K'].includes(size.value)) payload.ratio = ratio.value;
  if (negativePrompt.value.trim()) payload.negative_prompt = negativePrompt.value.trim();
  if (responseFormat.value === 'b64_json') payload.extra_body = { response_format: 'b64_json' };
  return payload;
}

let pollTimer = null;
const POLL_MAX_MS = 5 * 60 * 1000;
let pollStartTime = 0;

function stopPolling() {
  if (pollTimer) { clearTimeout(pollTimer); pollTimer = null; }
  polling.value = false;
}

function startPolling(target) {
  if (!target?.id) return;
  stopPolling();
  pollStartTime = Date.now();
  pollOnce(target);
}

async function pollOnce(target) {
  polling.value = true;
  try {
    const result = await getAgnesImage(target.id);
    if (task.value?.id === target.id) {
      task.value = { ...result };
      imageUrls.value = extractImageUrls(result);
      hydrateImages();
    }
    const existingIdx = history.value.findIndex(h => h.id === target.id);
    const record = { ...result, created_at: result.created_at || Date.now() / 1000, mode: target.mode || mode.value, 
      prompt: result.prompt || target.prompt || prompt.value, imageUrls: extractImageUrls(result) };
    if (existingIdx >= 0) history.value[existingIdx] = record;
    else history.value.unshift(record);
    if (result.status === 'completed') { UiMessage.success('图片生成完成！'); stopPolling(); }
    else if (result.status === 'failed') { UiMessage.error(result.error?.message || '生成失败'); stopPolling(); }
    else if (Date.now() - pollStartTime > POLL_MAX_MS) { UiMessage.warning('任务超时（5分钟）'); stopPolling(); }
    else pollTimer = setTimeout(() => pollOnce(target), 3000);
  } catch (error) {
    console.error(error);
    stopPolling();
  } finally { polling.value = false; }
}

function extractImageUrls(data) {
  if (!data?.data) return [];
  return data.data.map(img => ({ url: img.url || '', base64: img.b64_json || '', blobUrl: null }))
    .filter(item => item.url || item.base64);
}

// 获取图片源（优先使用后端代取后的 blob URL）
function getImageSrc(item) {
  if (item.blobUrl) return item.blobUrl;
  if (item.base64) return `data:image/png;base64,${item.base64}`;
  return '';
}

async function loadImageBlob(item) {
  if (item.blobUrl) return item.blobUrl;
  if (item.base64) {
    item.blobUrl = `data:image/png;base64,${item.base64}`;
    return item.blobUrl;
  }
  if (item.url) {
    try {
      const blob = await fetchAgnesMedia(item.url);
      item.blobUrl = URL.createObjectURL(blob);
      return item.blobUrl;
    } catch (e) {
      console.error('Failed to load image:', e);
      UiMessage.error(e?.message || '图片加载失败，请检查服务端 Agnes API Key 配置');
      return item.url;
    }
  }
  return '';
}

// 结果里只有 URL 时，通过后端代取渲染图片
function hydrateImages() {
  imageUrls.value.forEach((item) => {
    if (item.url && !item.blobUrl && !item.base64) {
      loadImageBlob(item);
    }
  });
}

function refreshCurrent() { if (task.value?.id) startPolling(task.value); }
function refreshHistory(row) { if (row?.id) startPolling(row); }

async function createTask() {
  if (creating.value) return;
  creating.value = true;
  try {
    const data = await createAgnesImage(buildPayload());
    task.value = { ...data, mode: mode.value, prompt: prompt.value.trim() };
    const urls = extractImageUrls(data);
    if (urls.length > 0) {
      imageUrls.value = urls;
      task.value.status = 'completed';
      history.value.unshift({ ...data, created_at: Date.now() / 1000, mode: mode.value, prompt: prompt.value.trim(), imageUrls: urls });
      hydrateImages();
      UiMessage.success('图片生成完成！');
    } else {
      imageUrls.value = [];
      UiMessage.success('任务已创建，正在生成…');
      startPolling(task.value);
    }
  } catch (error) {
    console.error(error);
  } finally { creating.value = false; }
}

function playHistory(row) { task.value = row; imageUrls.value = row.imageUrls || []; hydrateImages(); }

async function downloadImage(item, index) {
  const src = await loadImageBlob(item);
  if (!src) { UiMessage.warning('图片加载失败'); return; }
  const a = document.createElement('a');
  a.href = src;
  a.download = `image_${index + 1}.png`;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
}

async function copyImageUrl(item) {
  if (!item.url) return;
  try {
    await navigator.clipboard.writeText(item.url);
    UiMessage.success('链接已复制');
  } catch {
    UiMessage.warning('复制失败，请手动复制');
  }
}

async function previewImage(item) {
  const src = await loadImageBlob(item);
  if (src) window.open(src, '_blank');
}

function formatTime(ts) {
  if (!ts) return '-';
  const d = new Date(ts * 1000);
  const pad = n => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

onUnmounted(() => {
  stopPolling();
  imageUrls.value.forEach((item) => {
    if (item.blobUrl?.startsWith('blob:')) URL.revokeObjectURL(item.blobUrl);
  });
});
</script>

<style scoped lang="scss">
.agnes-image { max-width: 900px; margin: 0 auto; padding: 4px 0;
  .page-title { margin: 0 0 16px; font-family: var(--font-display); font-size: 21px; font-weight: 600; }
  .section-card { margin-bottom: 16px; border-radius: 12px; }
  .config-row { display: flex; gap: 12px; align-items: center; flex-wrap: wrap; .key-input { max-width: 420px; } }
  .tip { font-size: 12px; color: var(--text-muted); margin-left: 8px; }
  .action-row { margin-top: 8px; display: flex; gap: 12px; flex-wrap: wrap; }
  .image-list { width: 100%; }
  .image-row { display: flex; gap: 8px; margin-bottom: 8px; align-items: center; }
  .task-info .task-status { display: flex; align-items: center; gap: 12px; margin-bottom: 12px; }
  .task-id { font-family: var(--font-mono); color: var(--text-secondary); font-size: 14px; }
  .progress-bar { display: flex; align-items: center; gap: 16px; padding: 4px 0; }
  .image-result .image-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(280px, 1fr)); gap: 16px; margin-bottom: 16px; }
  .image-item { border-radius: 12px; overflow: hidden; border: 1px solid var(--border); background: var(--bg);
    .result-image { width: 100%; height: 280px; object-fit: contain; cursor: zoom-in; }
    .image-placeholder { height: 280px; display: flex; align-items: center; justify-content: center; color: var(--text-muted); }
    .image-actions { display: flex; gap: 8px; padding: 12px; background: var(--bg); }
  }
}
</style>
