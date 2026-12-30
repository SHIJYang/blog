<template>
  <div class="provider-panel">
    <div class="provider-toolbar">
      <div>
        <h3>模型供应商</h3>
      </div>
      <div class="provider-toolbar__actions">
        <UiSelect v-model="templateId" class="template-select" placeholder="选择模板">
          <UiOption
            v-for="item in templates"
            :key="item.key"
            :label="`模板 · ${item.name}`"
            :value="item.key"
          />
        </UiSelect>
        <UiverseCtaButton @click="addFromTemplate">
          添加供应商
        </UiverseCtaButton>
      </div>
    </div>

    <div v-if="loading && !props.providers.length" class="provider-loading">
      <UiSkeleton :rows="4" animated />
    </div>
    <div v-else-if="props.providers.length === 0" class="provider-empty">
      <UiEmpty description="暂无供应商" :image-size="72" />
    </div>
    <div v-else class="provider-grid">
      <article
        v-for="row in props.providers"
        :key="row.id"
        class="provider-card"
        :class="{ 'is-active': row.isActive === 1, 'is-off': row.enabled !== 1 }"
      >
        <header class="provider-card__head">
          <div class="provider-card__title">
            <strong>{{ row.name }}</strong>
            <UiTag v-if="row.isActive === 1" size="small" type="success" effect="dark">
              当前
            </UiTag>
          </div>
          <UiSwitch
            :model-value="row.enabled === 1"
            :loading="updatingId === row.id"
            @change="(val) => toggleEnabled(row, val)"
          />
        </header>

        <dl class="provider-meta">
          <div>
            <dt>模型</dt>
            <dd>{{ row.model || '—' }}</dd>
          </div>
          <div>
            <dt>接口地址</dt>
            <dd class="provider-url" :title="row.baseUrl">{{ row.baseUrl || '—' }}</dd>
          </div>
          <div>
            <dt>API Key</dt>
            <dd>
              <span v-if="row.apiKey" class="provider-key">••••{{ row.apiKey.slice(-4) }}</span>
              <UiTag v-else size="small" type="warning" effect="plain">未配置</UiTag>
            </dd>
          </div>
        </dl>

        <footer class="provider-card__foot">
          <UiButton
            size="small"
            :icon="Connection"
            :loading="testingId === row.id"
            @click="handleTest(row)"
          >
            测试
          </UiButton>
          <div class="provider-card__actions">
            <UiButton
              v-if="row.isActive !== 1"
              size="small"
              type="primary"
              plain
              :disabled="row.enabled !== 1"
              @click="handleActivate(row)"
            >
              设为当前
            </UiButton>
            <UiButton size="small" :icon="Edit" @click="openEdit(row)">编辑</UiButton>
            <UiButton
              size="small"
              type="danger"
              plain
              :icon="Delete"
              :disabled="row.isActive === 1"
              @click="handleDelete(row)"
            >
              删除
            </UiButton>
          </div>
        </footer>
      </article>
    </div>

    <!-- 新增 / 编辑供应商 -->
    <UiDialog
      v-model="dialogVisible"
      :title="isEdit ? '编辑供应商' : '添加供应商'"
      width="560px"
      destroy-on-close
    >
      <UiForm
        ref="formRef"
        :model="form"
        :rules="rules"
        label-position="top"
      >
        <div class="form-grid">
          <UiFormItem label="名称" prop="name">
            <UiInput v-model="form.name" placeholder="名称" />
          </UiFormItem>
          <UiFormItem label="模型" prop="model">
            <UiInput v-model="form.model" placeholder="模型 ID" />
          </UiFormItem>
        </div>
        <UiFormItem label="接口地址" prop="baseUrl">
          <UiInput v-model="form.baseUrl" placeholder="https://api.example.com/v1/chat/completions" />
        </UiFormItem>
        <UiFormItem label="API Key">
          <UiInput
            v-model="form.apiKey"
            type="password"
            show-password
            :placeholder="isEdit ? '留空保留原 Key' : 'API Key'"
          />
        </UiFormItem>
        <UiFormItem label="启用">
          <UiSwitch v-model="form.enabled" :active-value="1" :inactive-value="0" />
        </UiFormItem>
      </UiForm>
      <template #footer>
        <UiButton @click="dialogVisible = false">取消</UiButton>
        <UiverseCtaButton :loading="saving" @click="handleSave">保存</UiverseCtaButton>
      </template>
    </UiDialog>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Connection, Delete, Edit, Plus } from '@/components/ui/icons'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import {
  activateAiProvider,
  createAiProvider,
  deleteAiProvider,
  getAiProviders,
  testAiProvider,
  updateAiProvider
} from '@/api/aiProvider'

const props = defineProps({
  providers: {
    type: Array,
    default: () => []
  }
})
const emit = defineEmits(['changed'])

const loading = ref(false)
const saving = ref(false)
const updatingId = ref(null)
const testingId = ref(null)
const dialogVisible = ref(false)
const isEdit = ref(false)
const formRef = ref(null)
const templateId = ref('deepseek')

const templates = [
  {
    key: 'deepseek',
    name: 'DeepSeek',
    url: 'https://api.deepseek.com/v1/chat/completions',
    model: 'deepseek-v4-flash'
  },
  {
    key: 'agnes',
    name: 'Agnes',
    url: 'https://api.agnes-ai.cn/v1/chat/completions',
    model: 'agnes-3.0-flash'
  },
  { key: 'custom', name: '自定义', url: '', model: '' }
]

const form = reactive({
  id: null,
  name: '',
  baseUrl: '',
  model: '',
  apiKey: '',
  enabled: 1
})

const rules = {
  name: [{ required: true, message: '请填写名称', trigger: 'blur' }],
  baseUrl: [
    { required: true, message: '请填写接口地址', trigger: 'blur' },
    { pattern: /^https?:\/\//, message: '接口地址需以 http(s):// 开头', trigger: 'blur' }
  ],
  model: [{ required: true, message: '请填写模型', trigger: 'blur' }]
}

async function reload() {
  loading.value = true
  try {
    const res = await getAiProviders()
    const list = Array.isArray(res) ? res : res?.data || []
    emit('changed', list)
  } catch {
    // 拦截器已统一提示
  } finally {
    loading.value = false
  }
}

function resetForm() {
  Object.assign(form, {
    id: null,
    name: '',
    baseUrl: '',
    model: '',
    apiKey: '',
    enabled: 1
  })
}

function addFromTemplate() {
  const template = templates.find((item) => item.key === templateId.value) || templates[0]
  resetForm()
  isEdit.value = false
  Object.assign(form, {
    name: template.name === '自定义' ? '' : template.name,
    baseUrl: template.url,
    model: template.model
  })
  dialogVisible.value = true
}

function openEdit(row) {
  isEdit.value = true
  Object.assign(form, {
    id: row.id,
    name: row.name,
    baseUrl: row.baseUrl,
    model: row.model,
    apiKey: '',
    enabled: row.enabled
  })
  dialogVisible.value = true
}

async function handleSave() {
  formRef.value?.validate(async (valid) => {
    if (!valid) return
    saving.value = true
    try {
      if (isEdit.value) {
        await updateAiProvider(form.id, { ...form })
        UiMessage.success('供应商已更新')
      } else {
        await createAiProvider({ ...form })
        UiMessage.success('供应商已添加')
      }
      dialogVisible.value = false
      await reload()
    } catch (e) {
      UiMessage.error(e?.message || '保存失败')
    } finally {
      saving.value = false
    }
  })
}

async function handleActivate(row) {
  try {
    await activateAiProvider(row.id)
    UiMessage.success(`已切换为 ${row.name}`)
    await reload()
  } catch (e) {
    UiMessage.error(e?.message || '切换失败')
  }
}

async function toggleEnabled(row, value) {
  updatingId.value = row.id
  try {
    await updateAiProvider(row.id, { ...row, enabled: value ? 1 : 0, apiKey: '' })
    UiMessage.success(value ? '已启用' : '已停用')
    await reload()
  } catch (e) {
    UiMessage.error(e?.message || '操作失败')
  } finally {
    updatingId.value = null
  }
}

async function handleTest(row) {
  testingId.value = row.id
  try {
    const result = await testAiProvider(row.id)
    const reachable = result?.reachable === true || result?.reachable === 'true'
    if (reachable) {
      UiMessage.success(result?.message || '配置就绪')
    } else {
      UiMessage.warning(result?.message || '配置不可用')
    }
  } catch (e) {
    UiMessage.error(e?.message || '测试失败')
  } finally {
    testingId.value = null
  }
}

function handleDelete(row) {
  UiMessageBox.confirm(`确定删除供应商「${row.name}」？`, '删除确认', {
    confirmButtonText: '删除',
    cancelButtonText: '取消',
    type: 'warning'
  })
    .then(async () => {
      try {
        await deleteAiProvider(row.id)
        UiMessage.success('已删除')
        await reload()
      } catch (e) {
        UiMessage.error(e?.message || '删除失败')
      }
    })
    .catch(() => {})
}

onMounted(reload)
</script>

<style scoped lang="scss">
.provider-panel {
  display: flex;
  flex-direction: column;
  gap: 18px;
}

.provider-toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 14px;

  h3 {
    margin: 0;
    color: var(--text-primary);
    font-family: var(--font-display);
    font-size: 1.15rem;
    font-weight: 600;
  }

  p {
    margin: 5px 0 0;
    max-width: 680px;
    color: var(--text-secondary);
    font-size: 12.5px;
    line-height: 1.65;
  }
}

.provider-toolbar__actions {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-shrink: 0;
}

.template-select {
  width: 168px;
}

.provider-loading {
  padding: 10px 0;
}

.provider-empty {
  padding: 12px 0;
  background: var(--bg-elevated);
  border: 1px solid var(--border-subtle);
  border-radius: 10px;
}

.provider-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
}

.provider-card {
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding: 14px;
  background: var(--bg-elevated);
  border: 1px solid var(--border-subtle);
  border-radius: 10px;

  &.is-active {
    border-color: color-mix(in srgb, var(--accent) 55%, var(--border));
    box-shadow: inset 0 2px 0 var(--accent);
  }

  &.is-off .provider-meta {
    opacity: 0.62;
  }
}

.provider-card__head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
}

.provider-card__title {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;

  strong {
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 600;
  }
}

.provider-meta {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin: 0;

  > div {
    display: grid;
    grid-template-columns: 74px minmax(0, 1fr);
    gap: 10px;
    align-items: baseline;
  }

  dt {
    color: var(--text-muted);
    font-size: 11.5px;
  }

  dd {
    min-width: 0;
    margin: 0;
    color: var(--text-primary);
    font-size: 12.5px;
    overflow-wrap: anywhere;
  }
}

.provider-url {
  font-family: var(--font-mono);
  font-size: 11.5px !important;
  color: var(--text-secondary) !important;
}

.provider-key {
  font-family: var(--font-mono);
  font-size: 12px;
}

.provider-card__foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  margin-top: auto;
  padding-top: 10px;
  border-top: 1px solid var(--border-subtle);
}

.provider-card__actions {
  display: flex;
  align-items: center;
  gap: 4px;
}

.form-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0 14px;
}

@media (max-width: 1080px) {
  .provider-grid {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 760px) {
  .provider-toolbar,
  .provider-card__foot {
    flex-direction: column;
    align-items: stretch;
  }

  .provider-toolbar__actions {
    width: 100%;
  }

  .template-select {
    flex: 1;
    width: auto;
  }

  .provider-card__actions {
    flex-wrap: wrap;
  }

  .form-grid {
    grid-template-columns: 1fr;
  }
}
</style>
