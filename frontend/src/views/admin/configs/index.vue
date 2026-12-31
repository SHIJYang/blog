<template>
  <div class="site-config-page">
    <header class="page-head">
      <div class="page-head__actions">
        <UiButton :icon="Refresh" :loading="loading" @click="refreshAll">刷新</UiButton>
        <UiverseCtaButton @click="openDialog()">新增配置</UiverseCtaButton>
      </div>
    </header>

    <section class="stat-row" aria-label="配置统计">
      <article class="stat-item">
        <span>全部配置</span>
        <strong>{{ stats.total }}</strong>
      </article>
      <article class="stat-item">
        <span>公开读取</span>
        <strong>{{ stats.publicCount }}</strong>
      </article>
      <article class="stat-item">
        <span>仅后台私有</span>
        <strong>{{ stats.privateCount }}</strong>
      </article>
      <article class="stat-item">
        <span>敏感密钥</span>
        <strong>{{ stats.secretCount }}</strong>
      </article>
    </section>

    <section class="table-card">
      <div class="table-toolbar">
        <UiInput
          v-model="queryParams.keyword"
          class="search-input"
          placeholder="搜索配置名称或 Key"
          clearable
          :prefix-icon="Search"
          @clear="handleSearch"
          @keyup.enter="handleSearch"
        />
      </div>

      <UiTable
        v-loading="loading"
        :data="tableData"
        class="config-table"
        row-key="id"
      >
        <UiTableColumn label="配置项" min-width="230">
          <template #default="{ row }">
            <div class="config-item">
              <strong>{{ row.configName }}</strong>
              <code>{{ row.configKey }}</code>
            </div>
          </template>
        </UiTableColumn>

        <UiTableColumn label="配置值" min-width="260">
          <template #default="{ row }">
            <div v-if="row.isSecret === 1" class="secret-value">
              <span>••••••••</span>
              <UiTag size="small" type="warning" effect="plain">密钥</UiTag>
            </div>
            <span v-else class="config-value" :title="row.configValue || ''">
              {{ row.configValue || '—' }}
            </span>
          </template>
        </UiTableColumn>

        <UiTableColumn label="可见性" width="120">
          <template #default="{ row }">
            <UiTag
              size="small"
              :type="row.isPublic === 1 ? 'success' : 'info'"
              effect="plain"
            >
              {{ row.isPublic === 1 ? '公开' : '私有' }}
            </UiTag>
          </template>
        </UiTableColumn>

        <UiTableColumn label="操作" width="150" align="right" fixed="right">
          <template #default="{ row }">
            <UiButton link type="primary" :icon="Edit" @click="openDialog(row)">编辑</UiButton>
            <UiButton link type="danger" :icon="Delete" @click="handleDelete(row)">删除</UiButton>
          </template>
        </UiTableColumn>

        <template #empty>
          <UiEmpty description="没有找到匹配的配置项" :image-size="64" />
        </template>
      </UiTable>

      <div v-if="total > queryParams.size" class="pagination-row">
        <UiPagination
          v-model:current-page="queryParams.current"
          :page-size="queryParams.size"
          layout="total, prev, pager, next"
          :total="total"
          @current-change="handleCurrentChange"
        />
      </div>
    </section>

    <UiDialog
      v-model="dialogVisible"
      :title="isEdit ? '编辑配置' : '新增配置'"
      width="560px"
      destroy-on-close
    >
      <UiForm
        ref="formRef"
        :model="form"
        :rules="rules"
        label-position="top"
        @submit.prevent="handleSubmit"
      >
        <div class="form-grid">
          <UiFormItem label="配置名称" prop="configName">
            <UiInput v-model="form.configName" placeholder="配置名称" />
          </UiFormItem>
          <UiFormItem label="配置 Key" prop="configKey">
            <UiInput
              v-model="form.configKey"
              :disabled="isEdit"
              placeholder="sys.blog.title"
            />
          </UiFormItem>
        </div>

        <UiFormItem label="配置值" prop="configValue">
          <UiInput
            v-model="form.configValue"
            type="textarea"
            :rows="5"
            resize="vertical"
            placeholder="配置值"
          />
          <div v-if="form.isSecret === 1" class="form-warning">
            敏感密钥，请谨慎修改
          </div>
        </UiFormItem>

        <UiFormItem label="可见性" prop="isPublic">
          <UiRadioGroup v-model="form.isPublic">
            <UiRadio :value="1">公开（接口可读取）</UiRadio>
            <UiRadio :value="0">私有（仅后台）</UiRadio>
          </UiRadioGroup>
        </UiFormItem>
      </UiForm>

      <template #footer>
        <UiButton @click="dialogVisible = false">取消</UiButton>
        <UiverseCtaButton :loading="submitLoading" @click="handleSubmit">
          保存
        </UiverseCtaButton>
      </template>
    </UiDialog>
  </div>
</template>

<script setup>
import { onMounted, reactive, ref } from 'vue'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Delete, Edit, Plus, Refresh, Search } from '@/components/ui/icons'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import {
  createConfig,
  deleteConfig,
  getAllConfigs,
  getConfigPage,
  updateConfig
} from '@/api/config'

const loading = ref(false)
const submitLoading = ref(false)
const dialogVisible = ref(false)
const isEdit = ref(false)
const tableData = ref([])
const total = ref(0)
const formRef = ref(null)

const stats = reactive({
  total: 0,
  publicCount: 0,
  privateCount: 0,
  secretCount: 0
})

const queryParams = reactive({
  current: 1,
  size: 10,
  keyword: ''
})

const form = reactive({
  id: null,
  configName: '',
  configKey: '',
  configValue: '',
  isPublic: 1,
  isSecret: 0
})

const rules = {
  configName: [{ required: true, message: '配置名称不能为空', trigger: 'blur' }],
  configKey: [{ required: true, message: '配置 Key 不能为空', trigger: 'blur' }],
  configValue: [{ required: true, message: '配置值不能为空', trigger: 'blur' }],
  isPublic: [{ required: true, message: '请选择可见性', trigger: 'change' }]
}

async function loadStats() {
  try {
    const all = await getAllConfigs()
    const list = Array.isArray(all) ? all : all?.data || []
    stats.total = list.length
    stats.publicCount = list.filter((item) => item.isPublic === 1).length
    stats.privateCount = list.filter((item) => item.isPublic !== 1).length
    stats.secretCount = list.filter((item) => item.isSecret === 1).length
  } catch {
    // 统计失败不阻塞列表
  }
}

async function getList() {
  loading.value = true
  try {
    const res = await getConfigPage(queryParams)
    tableData.value = res?.records || []
    total.value = res?.total || 0
  } catch {
    // 拦截器已统一提示
  } finally {
    loading.value = false
  }
}

async function refreshAll() {
  await Promise.all([getList(), loadStats()])
}

function handleSearch() {
  queryParams.current = 1
  getList()
}

function handleCurrentChange(page) {
  queryParams.current = page
  getList()
}

function resetForm() {
  Object.assign(form, {
    id: null,
    configName: '',
    configKey: '',
    configValue: '',
    isPublic: 1,
    isSecret: 0
  })
}

function openDialog(row = null) {
  resetForm()
  if (row) {
    isEdit.value = true
    Object.assign(form, {
      id: row.id,
      configName: row.configName,
      configKey: row.configKey,
      configValue: row.configValue,
      isPublic: row.isPublic,
      isSecret: row.isSecret ?? 0
    })
  } else {
    isEdit.value = false
  }
  dialogVisible.value = true
}

function handleSubmit() {
  formRef.value?.validate(async (valid) => {
    if (!valid) return
    submitLoading.value = true
    try {
      const payload = {
        configName: form.configName,
        configKey: form.configKey,
        configValue: form.configValue,
        isPublic: form.isPublic
      }
      if (isEdit.value) {
        await updateConfig(payload)
        UiMessage.success('配置已更新')
      } else {
        await createConfig(payload)
        UiMessage.success('配置已创建')
      }
      dialogVisible.value = false
      await refreshAll()
    } catch {
      // 拦截器已统一提示
    } finally {
      submitLoading.value = false
    }
  })
}

function handleDelete(row) {
  UiMessageBox.confirm(
    `删除配置「${row.configName}」可能导致前后台读取异常，确定删除？`,
    '删除配置',
    {
      confirmButtonText: '删除',
      cancelButtonText: '取消',
      type: 'warning'
    }
  )
    .then(async () => {
      try {
        await deleteConfig(row.id)
        UiMessage.success('配置已删除')
        await refreshAll()
      } catch {
        // 拦截器已统一提示
      }
    })
    .catch(() => {})
}

onMounted(refreshAll)
</script>

<style scoped lang="scss">
.site-config-page {
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.page-head {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: 16px;
}

.page-head__actions {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-shrink: 0;
}

.stat-row {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: 12px;
}

.stat-item {
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding: 12px 16px;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 12px;

  span {
    color: var(--text-muted);
    font-size: 12px;
  }

  strong {
    color: var(--text-primary);
    font-family: var(--font-display);
    font-size: 28px;
    font-weight: 600;
    line-height: 1.2;
    font-variant-numeric: tabular-nums;
  }
}

.table-card {
  overflow: hidden;
  background: var(--bg-elevated);
  border: 1px solid var(--border);
  border-radius: 12px;
}

.table-toolbar {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 12px 16px;
  border-bottom: 1px solid var(--border-subtle);
}

.search-input {
  width: 300px;
  max-width: 100%;
}

.config-table {
  width: 100%;
}

.config-item {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;

  strong {
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 600;
  }

  code {
    color: var(--text-muted);
    font-family: var(--font-mono);
    font-size: 12px;
  }
}

.config-value {
  display: inline-block;
  max-width: 100%;
  overflow: hidden;
  color: var(--text-secondary);
  font-size: 14px;
  text-overflow: ellipsis;
  vertical-align: bottom;
  white-space: nowrap;
}

.secret-value {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  color: var(--text-muted);
  font-family: var(--font-mono);
  font-size: 12px;
}

.pagination-row {
  display: flex;
  justify-content: flex-end;
  padding: 12px 16px;
  border-top: 1px solid var(--border-subtle);
}

.form-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0 16px;
}

.form-warning {
  margin-top: 8px;
  color: var(--warning);
  font-size: 12px;
  line-height: 1.5;
}

@media (max-width: 900px) {
  .stat-row {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 520px) {
  .stat-row {
    gap: 8px;
  }

  .stat-item {
    padding: 12px 8px;
  }

  .stat-item span {
    font-size: 12px;
  }

  .stat-item strong {
    font-size: 21px;
  }

  .page-head {
    flex-direction: column;
    align-items: stretch;
  }

  .page-head__actions .ui-btn {
    flex: 1;
  }
}

@media (max-width: 760px) {
  .page-head,
  .table-toolbar {
    flex-direction: column;
    align-items: stretch;
  }

  .page-head__actions {
    justify-content: flex-start;
  }

  .search-input {
    width: 100%;
  }

  .form-grid {
    grid-template-columns: 1fr;
  }
}
</style>
