<!--
  记忆功能组件 4：MemoryEditDialog
  - 编辑记忆：标题 / 情绪标签（多选+自定义）/ 正文
  - 打开时拉取详情填充；保存后 emit('saved')
-->
<template>
  <el-dialog v-model="visible" title="编辑记忆" width="560px" class="memory-dialog" append-to-body>
    <el-form label-position="top" class="memory-form">
      <el-form-item label="标题">
        <el-input v-model="form.autoTitle" placeholder="记忆标题" maxlength="100" />
      </el-form-item>
      <el-form-item label="情绪标签">
        <el-select
          v-model="form.emotions"
          multiple
          filterable
          allow-create
          default-first-option
          placeholder="选择或输入情绪标签"
          style="width: 100%"
        >
          <el-option v-for="e in emotionOptions" :key="e" :label="e" :value="e" />
        </el-select>
      </el-form-item>
      <el-form-item label="正文">
        <el-input
          v-model="form.finalDiary"
          type="textarea"
          :rows="7"
          resize="vertical"
          placeholder="这段记忆的正文（日记）"
        />
      </el-form-item>
    </el-form>
    <template #footer>
      <span class="dialog-footer">
        <el-button @click="visible = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="save">保存</el-button>
      </span>
    </template>
  </el-dialog>
</template>

<script setup lang="ts">
import { ref, reactive, watch } from 'vue'
import { ElMessage } from 'element-plus'
import { getMemoryDetail, updateMemory, getMemoryEmotionStats } from '@/api/memory'

const props = defineProps<{ modelValue: boolean; memoryId: number | null }>()
const emit = defineEmits<{ (e: 'update:modelValue', v: boolean): void; (e: 'saved'): void }>()

// 用 ref 桥接 v-model
const visible = ref(false)
watch(() => props.modelValue, (v) => { visible.value = v })
watch(visible, (v) => emit('update:modelValue', v))

const saving = ref(false)
const form = reactive<{ memoryId: number | null; autoTitle: string; emotions: string[]; finalDiary: string }>({
  memoryId: null, autoTitle: '', emotions: [], finalDiary: ''
})
const emotionOptions = ref<string[]>([])

// 打开时填充数据 + 加载可选情绪
watch(() => props.modelValue, async (v) => {
  if (!v || props.memoryId == null) return
  loadEmotionOptions()
  form.memoryId = props.memoryId
  form.autoTitle = ''
  form.emotions = []
  form.finalDiary = ''
  try {
    const detail = await getMemoryDetail(props.memoryId)
    const note = (detail as any)?.note || {}
    form.autoTitle = note?.autoTitle || ''
    form.emotions = note?.emotions ? String(note.emotions).split(',').map((s: string) => s.trim()).filter(Boolean) : []
    form.finalDiary = note?.finalDiary || ''
  } catch (e) { /* 拉详情失败也允许编辑当前项 */ }
})

// 可选情绪标签（已有 + 预置）
async function loadEmotionOptions() {
  try {
    const res = await getMemoryEmotionStats()
    const list = Array.isArray(res) ? res : []
    const seen = new Set<string>()
    const arr = list.map((i: any) => i?.emotion).filter((e: any) => e && !seen.has(e) && seen.add(e))
    const presets = ['松弛', '治愈', '疲惫', '开心', '平淡', '想念', '充实']
    presets.forEach((p) => { if (!seen.has(p)) { seen.add(p); arr.push(p) } })
    emotionOptions.value = arr
  } catch {
    emotionOptions.value = ['松弛', '治愈', '疲惫', '开心', '平淡', '想念', '充实']
  }
}

// 保存
async function save() {
  if (form.memoryId == null) return
  saving.value = true
  try {
    await updateMemory({
      memoryId: form.memoryId,
      autoTitle: form.autoTitle.trim() || undefined,
      emotions: form.emotions,
      finalDiary: form.finalDiary
    })
    ElMessage.success('已保存')
    visible.value = false
    emit('saved')
  } catch (e: any) {
    ElMessage.error(e?.message || '保存失败')
  } finally {
    saving.value = false
  }
}
</script>

<style lang="scss">
/* el-dialog 会传送到 body，样式用全局类名限定在 .memory-dialog 内 */
.memory-dialog {
  --el-dialog-bg-color: var(--bg-elevated);
  --el-dialog-padding-primary: 0;
  border: 1px solid var(--border);
  border-radius: 12px;
  box-shadow: var(--shadow-soft);
  overflow: hidden;
}

.memory-dialog .el-dialog__header {
  padding: 22px 26px 12px;
  margin-right: 0;
}

.memory-dialog .el-dialog__title {
  font-family: var(--font-display);
  font-size: 1.35rem;
  font-weight: 500;
  letter-spacing: -0.015em;
  color: var(--text-primary);
}

.memory-dialog .el-dialog__headerbtn {
  top: 18px;
  right: 18px;
}

.memory-dialog .el-dialog__body {
  padding: 8px 26px 18px;
}

.memory-dialog .el-dialog__footer {
  padding: 0 26px 22px;
}

.memory-dialog .el-form-item {
  margin-bottom: 18px;
}

.memory-dialog .el-form-item__label {
  margin-bottom: 6px;
  font-family: var(--font-ui);
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.06em;
  line-height: 1.4;
  color: var(--text-secondary);
}

.memory-dialog .el-input__wrapper,
.memory-dialog .el-select__wrapper,
.memory-dialog .el-textarea__inner {
  background: var(--bg);
  box-shadow: 0 0 0 1px var(--border) inset;
  border-radius: 2px;
}

.memory-dialog .el-input__wrapper.is-focus,
.memory-dialog .el-select__wrapper.is-focused,
.memory-dialog .el-textarea__inner:focus {
  box-shadow: 0 0 0 1px var(--accent) inset;
}

.memory-dialog .el-textarea__inner {
  font-family: var(--font-body);
  font-size: 0.95rem;
  line-height: 1.8;
  color: var(--text-primary);
}

.memory-dialog .el-button {
  min-width: 76px;
  border-radius: 2px;
}

.memory-dialog .el-button:not(.el-button--primary) {
  --el-button-bg-color: transparent;
  --el-button-border-color: var(--border);
  --el-button-text-color: var(--text-secondary);
  --el-button-hover-bg-color: var(--surface);
  --el-button-hover-border-color: var(--text-muted);
  --el-button-hover-text-color: var(--text-primary);
}
</style>
