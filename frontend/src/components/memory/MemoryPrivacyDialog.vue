<!--
  记忆功能组件 5：MemoryPrivacyDialog
  - 设置记忆隐私等级：0-公开 / 1-私密 / 2-封存
  - 保存后 emit('saved')
-->
<template>
  <el-dialog v-model="visible" title="设置记忆隐私" width="480px" class="memory-dialog memory-dialog--privacy" append-to-body>
    <el-radio-group v-model="privacy" class="privacy-group">
      <el-radio v-for="opt in options" :key="opt.value" :value="opt.value" class="privacy-option">
        <span class="privacy-option__body">
          <span class="privacy-option__title">{{ opt.label }}</span>
          <span class="privacy-option__desc">{{ opt.desc }}</span>
        </span>
      </el-radio>
    </el-radio-group>
    <template #footer>
      <span class="dialog-footer">
        <el-button @click="visible = false">取消</el-button>
        <el-button type="primary" :loading="saving" @click="save">保存</el-button>
      </span>
    </template>
  </el-dialog>
</template>

<script setup lang="ts">
import { ref, watch } from 'vue'
import { ElMessage } from 'element-plus'
import { setMemoryPrivacy } from '@/api/memory'

const props = defineProps<{ modelValue: boolean; memoryId: number | null; current?: number }>()
const emit = defineEmits<{ (e: 'update:modelValue', v: boolean): void; (e: 'saved'): void }>()

const visible = ref(false)
watch(() => props.modelValue, (v) => { visible.value = v })
watch(visible, (v) => emit('update:modelValue', v))

const privacy = ref(1)
const saving = ref(false)

const options = [
  { value: 0, label: '公开', desc: '可联动博客，可随意召回。' },
  { value: 1, label: '私密', desc: '仅本人可见，AI 温和关联。' },
  { value: 2, label: '封存', desc: 'AI 永不主动提及，仅作存档。' }
]

watch(() => props.modelValue, (v) => {
  if (v) privacy.value = props.current ?? 1
})

// 保存
async function save() {
  if (props.memoryId == null) return
  saving.value = true
  try {
    await setMemoryPrivacy(props.memoryId, privacy.value)
    ElMessage.success('隐私已更新')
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
.memory-dialog--privacy .el-dialog__body {
  padding-top: 10px;
}

.memory-dialog--privacy .privacy-group {
  display: flex;
  flex-direction: column;
  gap: 10px;
  width: 100%;
}

.memory-dialog--privacy .privacy-option {
  display: flex;
  align-items: flex-start;
  width: 100%;
  height: auto;
  margin: 0;
  padding: 13px 14px;
  border: 1px solid var(--border);
  border-radius: 6px;
  background: var(--bg);
  white-space: normal;
  transition: border-color 0.2s, background 0.2s;
}

.memory-dialog--privacy .privacy-option:hover {
  border-color: var(--accent-medium);
}

.memory-dialog--privacy .privacy-option.is-checked {
  border-color: var(--accent);
  background: var(--accent-soft);
}

.memory-dialog--privacy .privacy-option .el-radio__input {
  margin-top: 2px;
}

.memory-dialog--privacy .privacy-option .el-radio__label {
  flex: 1;
  padding-left: 10px;
  white-space: normal;
}

.memory-dialog--privacy .privacy-option__body {
  display: flex;
  flex-direction: column;
  gap: 3px;
}

.memory-dialog--privacy .privacy-option__title {
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 600;
  color: var(--text-primary);
}

.memory-dialog--privacy .privacy-option__desc {
  font-family: var(--font-body);
  font-size: 13px;
  line-height: 1.6;
  color: var(--text-secondary);
}
</style>
