<!--
  记忆功能组件 4：MemoryEditDialog
  - 编辑记忆：标题 / 情绪标签（多选+自定义）/ 正文
  - 打开时拉取详情填充；保存后 emit('saved')
-->
<template>
  <UiDialog v-model="visible" title="编辑记忆" width="560px" class="memory-dialog" append-to-body>
    <UiForm label-position="top" class="memory-form">
      <UiFormItem label="标题">
        <UiInput v-model="form.autoTitle" placeholder="记忆标题" maxlength="100" />
      </UiFormItem>
      <UiFormItem label="情绪标签">
        <UiSelect
          v-model="form.emotions"
          multiple
          filterable
          allow-create
          default-first-option
          placeholder="情绪标签"
          style="width: 100%"
        >
          <UiOption v-for="e in emotionOptions" :key="e" :label="e" :value="e" />
        </UiSelect>
      </UiFormItem>
      <UiFormItem label="正文">
        <UiInput
          v-model="form.finalDiary"
          type="textarea"
          :rows="7"
          resize="vertical"
          placeholder="正文"
        />
      </UiFormItem>
    </UiForm>
    <template #footer>
      <span class="dialog-footer">
        <UiButton @click="visible = false">取消</UiButton>
        <UiButton type="primary" :loading="saving" @click="save">保存</UiButton>
      </span>
    </template>
  </UiDialog>
</template>

<script setup lang="ts">
import { ref, reactive, watch } from 'vue'
import { UiMessage } from '@/components/ui/feedback'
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
    UiMessage.success('已保存')
    visible.value = false
    emit('saved')
  } catch (e: any) {
    UiMessage.error(e?.message || '保存失败')
  } finally {
    saving.value = false
  }
}
</script>

<style lang="scss">
/* UiDialog 传送到 body，通过 .memory-dialog 类限定内部样式 */
.memory-dialog {
  border-radius: 14px;
}

.memory-dialog .ui-dialog__header {
  padding: 22px 26px 12px;
}

.memory-dialog .ui-dialog__title {
  font-family: var(--font-display);
  font-size: 1.35rem;
  font-weight: 600;
  letter-spacing: -0.015em;
  color: var(--text-primary);
}

.memory-dialog .ui-dialog__body {
  padding: 8px 26px 18px;
}

.memory-dialog .ui-dialog__footer {
  padding: 0 26px 22px;
}

.memory-dialog .ui-form-item {
  margin-bottom: 18px;
}

.memory-dialog .ui-form-item__label {
  margin-bottom: 6px;
  font-family: var(--font-ui);
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.06em;
  line-height: 1.4;
  color: var(--text-secondary);
}

.memory-dialog .ui-input,
.memory-dialog .ui-select {
  background: var(--bg);
}

.memory-dialog textarea.ui-input__inner {
  font-family: var(--font-body);
  font-size: 0.95rem;
  line-height: 1.8;
  color: var(--text-primary);
}

.memory-dialog .ui-btn {
  min-width: 76px;
}
</style>
