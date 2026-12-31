<template>
  <div class="agnes-video">
    <!-- 生成参数 -->
    <UiCard class="section-card" shadow="never">
      <template #header>
        <span>生成参数</span>
      </template>

      <UiForm label-width="110px" label-position="left">
        <UiFormItem label="生成模式">
          <UiRadioGroup v-model="mode" @change="onModeChange">
            <UiRadio value="t2v">文生视频</UiRadio>
            <UiRadio value="i2v">图生视频</UiRadio>
            <UiRadio value="keyframes">关键帧动画</UiRadio>
          </UiRadioGroup>
        </UiFormItem>

        <!-- 文生视频 -->
        <template v-if="mode === 't2v'">
          <UiFormItem label="提示词">
            <UiInput v-model="prompt" type="textarea" :rows="5" placeholder="描述画面" />
          </UiFormItem>
        </template>

        <!-- 图生视频 -->
        <template v-else-if="mode === 'i2v'">
          <UiFormItem label="提示词">
            <UiInput v-model="prompt" type="textarea" :rows="4" placeholder="描述动作" />
          </UiFormItem>
          <UiFormItem label="图片 URL">
            <UiInput v-model="imageUrl" placeholder="https://…" />
          </UiFormItem>
          <UiFormItem label="预览">
            <UiImage v-if="imageUrl" :src="imageUrl" fit="contain" class="preview-img"
              :preview-src-list="[imageUrl]" />
          </UiFormItem>
        </template>

        <!-- 关键帧动画 -->
        <template v-else>
          <UiFormItem label="提示词">
            <UiInput v-model="prompt" type="textarea" :rows="4" placeholder="描述转场" />
          </UiFormItem>
          <UiFormItem label="首尾帧图片">
            <div class="keyframes-list">
              <div class="keyframe-row">
                <span class="frame-label">首帧</span>
                <UiInput v-model="keyframes[0]" placeholder="https://…" />
              </div>
              <div class="keyframe-row">
                <span class="frame-label">尾帧</span>
                <UiInput v-model="keyframes[1]" placeholder="https://…" />
              </div>
            </div>
          </UiFormItem>
        </template>

        <!-- 通用参数 -->
        <UiFormItem v-if="mode === 't2v'" label="画面比例">
          <UiRadioGroup v-model="aspectRatio">
            <UiRadio value="16:9">16:9 横版</UiRadio>
            <UiRadio value="9:16">9:16 竖版</UiRadio>
            <UiRadio value="1:1">1:1 方形</UiRadio>
            <UiRadio value="4:3">4:3</UiRadio>
            <UiRadio value="3:4">3:4 竖版</UiRadio>
            <UiRadio value="21:9">21:9 超宽</UiRadio>
          </UiRadioGroup>
        </UiFormItem>

        <UiFormItem label="目标时长">
          <UiSelect v-model="durationPreset" style="width: 200px">
            <UiOption label="4 秒" value="4" />
            <UiOption label="5 秒" value="5" />
            <UiOption label="8 秒" value="8" />
            <UiOption label="10 秒" value="10" />
            <UiOption label="12 秒" value="12" />
          </UiSelect>
        </UiFormItem>

        <UiFormItem label="输出规格">
          <span>720P</span>
        </UiFormItem>

        <UiFormItem label="随机种子">
          <UiInputNumber v-model="seed" :min="0" :step="1" placeholder="随机" />
          <UiButton v-if="seed !== undefined && seed !== null && seed !== ''" link type="primary"
            @click="seed = undefined">清空</UiButton>
        </UiFormItem>
      </UiForm>

      <div class="action-row">
        <UiverseCtaButton :loading="creating" :disabled="!canCreate" @click="createTask">
          <Video v-if="!creating" :size="18" />
          {{ creating ? '创建任务中…' : '创建生成任务' }}
        </UiverseCtaButton>
        <UiButton size="large" @click="resetForm">重置</UiButton>
      </div>
    </UiCard>

    <!-- 任务与结果 -->
    <UiCard class="section-card" shadow="never">
      <template #header>
        <span>任务与结果</span>
      </template>

      <!-- 任务状态 -->
      <div v-if="task" class="task-info">
        <div class="task-status">
          <UiTag :type="statusTagType" size="large">{{ task.status }}</UiTag>
          <span class="task-id">video_id: {{ task.video_id || task.id }}</span>
        </div>

        <div v-if="['queued', 'pending', 'in_progress', 'processing'].includes(task.status)" class="progress-bar">
          <UiButton type="primary" plain :loading="polling" @click="refreshCurrent">刷新状态</UiButton>
        </div>

        <!-- 完成 → 展示视频 -->
        <div v-if="task.status === 'completed' && videoUrl" class="video-result">
          <video :src="videoUrl" controls autoplay muted loop class="result-video" />
          <div class="video-meta">
            <span>分辨率: {{ task.size || '720P' }}</span>
            <span>时长: {{ task.seconds }}s</span>
          </div>
          <div class="action-row">
            <UiverseCtaButton @click="downloadVideo">下载视频</UiverseCtaButton>
            <UiButton @click="copyVideoUrl">复制视频 URL</UiButton>
          </div>
        </div>

        <!-- 失败 -->
        <UiAlert v-if="task.status === 'failed'" type="error" :title="task.error?.message || '生成失败，请查看错误信息'" show-icon
          :closable="false">
          <template v-if="task.error?.code">
            <p class="error-code">错误码：{{ task.error.code }}</p>
          </template>
        </UiAlert>
      </div>

      <UiEmpty v-else description="暂无任务" />
    </UiCard>

    <!-- 历史任务 -->
    <UiCard v-if="history.length" class="section-card" shadow="never">
      <template #header>
        <span>历史任务</span>
      </template>
      <UiTable :data="history" size="small">
        <UiTableColumn prop="created_at" label="创建时间" width="170">
          <template #default="{ row }">{{ formatTime(row.created_at) }}</template>
        </UiTableColumn>
        <UiTableColumn prop="mode" label="模式" width="90" />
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
            <UiButton v-if="row.status === 'completed' && row.videoUrl" link type="primary" @click="playHistory(row)">
              播放
            </UiButton>
            <UiButton v-else-if="['queued', 'in_progress'].includes(row.status)" link type="primary"
              @click="refreshHistory(row)">
              刷新
            </UiButton>
          </template>
        </UiTableColumn>
      </UiTable>
    </UiCard>
  </div>
</template>

<script setup>
import { ref, computed, onUnmounted } from 'vue';
import { UiMessage } from '@/components/ui/feedback';
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue';
import { Video } from 'lucide-vue-next';
import { createAgnesVideo, getAgnesVideo } from '@/api/agnes';

// 清理旧版纯前端直连时遗留在浏览器里的 API Key
localStorage.removeItem('agnes_api_key');

// ==================== 常量 ====================
const MODEL = 'agnes-video-2.5-flash';

// ==================== 状态 ====================
const mode = ref('t2v');
const prompt = ref('');
const imageUrl = ref('');
const keyframes = ref(['', '']);
const aspectRatio = ref('9:16');
const durationPreset = ref('5');
const seed = ref(undefined);

const creating = ref(false);
const polling = ref(false);
const task = ref(null);
const videoUrl = ref('');
const history = ref([]);

// ==================== 计算属性 ====================
const canCreate = computed(() => {
  if (!prompt.value.trim()) return false;
  if (mode.value === 'i2v' && !imageUrl.value.trim()) return false;
  if (mode.value === 'keyframes') {
    const valid = keyframes.value.filter((u) => u.trim());
    if (valid.length < 1) return false;
  }
  return true;
});

const statusTagType = computed(() => {
  const map = { completed: 'success', failed: 'danger', in_progress: 'warning', processing: 'warning', queued: 'info', pending: 'info' };
  return map[task.value?.status] || 'info';
});

// ==================== 方法 ====================
function onModeChange() {
  if (mode.value === 'keyframes' && keyframes.value.length < 2) {
    keyframes.value = ['', ''];
  }
}

function resetForm() {
  stopPolling();
  mode.value = 't2v';
  prompt.value = '';
  imageUrl.value = '';
  keyframes.value = ['', ''];
  aspectRatio.value = '9:16';
  durationPreset.value = '5';
  seed.value = undefined;
  task.value = null;
  videoUrl.value = '';
}

function buildPayload() {
  const payload = {
    prompt: prompt.value.trim(),
    seconds: durationPreset.value,
    mode: mode.value === 't2v' ? 'text' : 'keyframe'
  };
  // 关键帧/图生视频的输出宽高比由输入图片决定，上游不接受 aspect_ratio
  if (payload.mode === 'text') payload.aspect_ratio = aspectRatio.value;
  if (seed.value !== undefined && seed.value !== null && seed.value !== '') payload.seed = seed.value;

  if (mode.value === 'i2v') {
    payload.first_frame = imageUrl.value.trim();
  } else if (mode.value === 'keyframes') {
    const first = keyframes.value[0]?.trim();
    const last = keyframes.value[1]?.trim();
    if (first) payload.first_frame = first;
    if (last) payload.last_frame = last;
  }
  return payload;
}

// ==================== 轮询控制（单链，防重入） ====================
let pollTimer = null;
let pollChainVideoId = null; // 当前轮询链对应的 video_id，新链会取代旧链
let pollStartTime = 0; // 当前轮询链开始时间，用于超时保护
const POLL_MAX_MS = 20 * 60 * 1000; // 最多等 20 分钟（生成通常几分钟内完成）

// 停止当前轮询链
function stopPolling() {
  if (pollTimer) {
    clearTimeout(pollTimer);
    pollTimer = null;
  }
  pollChainVideoId = null;
  polling.value = false;
}

// 启动一条新的轮询链（自动先停旧的）
function startPolling(target) {
  if (!target?.video_id) return;
  stopPolling();
  pollChainVideoId = target.video_id;
  pollStartTime = Date.now();
  pollOnce(target);
}

// 轮询一次，未完成则 5 秒后继续（同一链内）
async function pollOnce(target) {
  // 已被新链取代或已停止，放弃本次请求结果
  if (pollChainVideoId !== target.video_id) return;

  polling.value = true;
  try {
    const result = await getAgnesVideo(target.video_id, MODEL);
    if (pollChainVideoId !== target.video_id) return; // 已被取代/停止

    // 更新当前任务（保留原始 video_id，兼容轮询响应只有 id 的情况）
    const curId = task.value && (task.value.video_id || task.value.id);
    if (curId && curId === target.video_id) {
      task.value = {
        ...result,
        video_id: task.value.video_id || result.video_id || result.id,
        mode: task.value.mode,
        prompt: task.value.prompt
      };
      videoUrl.value = result.metadata?.url || result.url || ''; // 兼容 url 在顶层或 metadata 内
    }

    // 记录历史（用轮询时的 video_id，避免被响应覆盖）
    const existingIdx = history.value.findIndex((h) => h.video_id === target.video_id);
    const record = {
      ...result,
      video_id: target.video_id,
      videoUrl: result.metadata?.url || result.url || '',
      created_at: result.created_at || Date.now() / 1000,
      mode: target.mode || mode.value,
      prompt: result.prompt || target.prompt || prompt.value
    };
    if (existingIdx >= 0) {
      history.value[existingIdx] = record;
    } else {
      history.value.unshift(record);
    }

    if (result.status === 'completed') {
      UiMessage.success('视频生成完成！');
      stopPolling();
    } else if (result.status === 'failed') {
      UiMessage.error(result.error?.message || '生成失败');
      stopPolling();
    } else if (pollChainVideoId === target.video_id) {
      // 未完成且未被取代，5 秒后继续轮询（超时保护：排队过久视为异常，停止自动轮询）
      if (Date.now() - pollStartTime > POLL_MAX_MS) {
        UiMessage.warning('任务排队/生成时间过长（超过 20 分钟），已停止自动轮询，可稍后手动刷新');
        stopPolling();
      } else {
        pollTimer = setTimeout(() => pollOnce(target), 5000);
      }
    }
  } catch (error) {
    // 请求层拦截器已统一提示错误，这里只停止轮询，避免重复 toast
    console.error(error);
    stopPolling();
  } finally {
    polling.value = false;
  }
}

// 手动刷新当前任务
function refreshCurrent() {
  if (!task.value?.video_id) return;
  startPolling(task.value);
}

// 历史记录里刷新某条任务
function refreshHistory(row) {
  if (!row?.video_id) return;
  startPolling(row);
}

// 创建视频任务（经后端代理，防重复点击）
async function createTask() {
  if (creating.value) return; // 防止重复提交
  creating.value = true;
  try {
    const data = await createAgnesVideo(buildPayload());
    task.value = {
      ...data,
      mode: mode.value,
      prompt: prompt.value.trim()
    };
    videoUrl.value = '';
    UiMessage.success('任务已创建，正在排队生成…');
    // 创建后自动开始轮询
    startPolling(task.value);
  } catch (error) {
    // 请求层拦截器已统一提示创建失败原因
    console.error(error);
  } finally {
    creating.value = false;
  }
}

function playHistory(row) {
  task.value = row;
  videoUrl.value = row.videoUrl;
}

function downloadVideo() {
  if (!videoUrl.value) return;
  const a = document.createElement('a');
  a.href = videoUrl.value;
  a.download = `${task.value.video_id}.mp4`;
  a.target = '_blank';
  a.click();
}

async function copyVideoUrl() {
  try {
    await navigator.clipboard.writeText(videoUrl.value);
    UiMessage.success('视频 URL 已复制');
  } catch {
    UiMessage.warning('复制失败，请手动复制');
  }
}

function formatTime(ts) {
  if (!ts) return '-';
  const d = new Date(ts * 1000);
  const pad = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

onUnmounted(() => {
  stopPolling(); // 离开页面时清理轮询定时器
});
</script>

<style scoped lang="scss">
.agnes-video {
  max-width: 900px;
  margin: 0 auto;
  padding: 4px 0;

  .page-title {
    margin: 0 0 16px;
    font-size: 21px;
    font-weight: 600;
  }

  .section-card {
    margin-bottom: 16px;
    border-radius: 10px;
  }

  .config-row {
    display: flex;
    gap: 12px;
    align-items: center;
    flex-wrap: wrap;

    .key-input {
      max-width: 420px;
    }
  }

  .error-tip {
    color: var(--danger);
  }

  .error-code {
    font-family: monospace;
    font-size: 12px;
    margin-top: 8px;
    opacity: 0.8;
  }

  .tip {
    font-size: 12px;
    color: var(--text-muted);
    margin-left: 8px;
  }

  .preview-img {
    width: 160px;
    height: 160px;
    border-radius: 10px;
    border: 1px solid var(--border);
  }

  .keyframes-list {
    width: 100%;

    .keyframe-row {
      display: flex;
      gap: 8px;
      margin-bottom: 8px;
      align-items: center;
    }
  }

  .frame-label {
    flex: none;
    color: var(--text-muted);
    font-size: 12px;
  }

  .action-row {
    margin-top: 8px;
    display: flex;
    gap: 12px;
    flex-wrap: wrap;
  }

  .task-info {
    .task-status {
      display: flex;
      align-items: center;
      gap: 12px;
      margin-bottom: 12px;

      .task-id {
        font-family: monospace;
        color: var(--text-secondary);
        font-size: 14px;
      }

      .task-progress {
        color: var(--text-muted);
        font-size: 14px;
      }
    }

    .progress-bar {
      display: flex;
      align-items: center;
      gap: 16px;
      padding: 4px 0;
    }

    .video-result {
      .result-video {
        width: 100%;
        max-width: 480px;
        border-radius: 10px;
        background: #000;
      }

      .video-meta {
        margin: 8px 0;
        font-size: 14px;
        color: var(--text-secondary);
        display: flex;
        gap: 16px;
        flex-wrap: wrap;
      }
    }
  }
}
</style>
