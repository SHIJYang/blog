<template>
  <div class="tag-management">
    <!-- 头部搜索与操作区 -->
    <div class="admin-filter-bar">
      <div class="admin-filter-controls">
        <UiInput v-model="queryParams.keyword" placeholder="搜索标签名称" clearable style="width: 260px;"
          @clear="handleSearch" @keyup.enter="handleSearch">
          <template #append>
            <UiButton :icon="Search" aria-label="搜索标签" @click="handleSearch" />
          </template>
        </UiInput>
      </div>
      <div class="admin-filter-actions">
        <UiverseCtaButton @click="openDialog()">新增标签</UiverseCtaButton>
      </div>
    </div>

    <!-- 数据表格 -->
    <UiTable :data="tableData" v-loading="loading" border style="width: 100%; margin-top: 16px;">
      <UiTableColumn prop="id" label="ID" width="100" align="center" />
      <UiTableColumn prop="name" label="标签名称" min-width="150" />
      <UiTableColumn prop="createTime" label="创建时间" width="220" align="center" :formatter="timeCell" />

      <UiTableColumn label="操作" width="180" align="center" fixed="right">
        <template #default="scope">
          <UiButton size="small" text :icon="Edit" @click="openDialog(scope.row)">
            编辑
          </UiButton>
          <UiButton size="small" text type="danger" :icon="Delete" @click="handleDelete(scope.row)">
            删除
          </UiButton>
        </template>
      </UiTableColumn>
    </UiTable>

    <!-- 分页器 -->
    <div class="pagination-container">
      <UiPagination v-model:current-page="queryParams.current" v-model:page-size="queryParams.size"
        :page-sizes="[10, 20, 50]" layout="total, sizes, prev, pager, next, jumper" :total="total"
        @size-change="handleSizeChange" @current-change="handleCurrentChange" />
    </div>

    <!-- 新增 / 编辑弹窗 -->
    <UiDialog v-model="dialogVisible" :title="form.id ? '编辑标签' : '新增标签'" width="400px" @closed="resetForm">
      <UiForm ref="formRef" :model="form" :rules="rules" label-width="80px">
        <UiFormItem label="标签名称" prop="name">
          <UiInput v-model="form.name" placeholder="名称" maxlength="30" show-word-limit />
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="dialogVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="submitLoading" @click="handleSubmit">
            确定
          </UiverseCtaButton>
        </span>
      </template>
    </UiDialog>
  </div>
</template>

<script setup>
import { ref, reactive, onMounted } from 'vue'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Plus, Edit, Delete, Search } from '@/components/ui/icons'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import { formatDateTime } from '@/utils/format'

// 表格时间列：后端可能给带 Z 的 UTC 串，统一按北京时间展示
const timeCell = (row, column, cellValue) => formatDateTime(cellValue) || '-'
import {
  getTagPage,
  createTag,
  updateTag,
  deleteTag
} from '@/api/tag'

const loading = ref(false)
const submitLoading = ref(false)
const dialogVisible = ref(false)
const tableData = ref([])
const total = ref(0)
const formRef = ref(null)

const queryParams = reactive({
  current: 1,
  size: 10,
  keyword: ''
})

const form = reactive({
  id: null,
  name: ''
})

const rules = {
  name: [
    { required: true, message: '标签名称不能为空', trigger: 'blur' },
    { validator: (rule, value, callback) => {
      if (!value || !value.trim()) {
        callback(new Error('标签名称不能为纯空格'))
      } else {
        callback()
      }
    }, trigger: 'blur' }
  ]
}

const getList = async () => {
  loading.value = true
  try {
    const res = await getTagPage(queryParams)
    tableData.value = res?.records || []
    total.value = res?.total || 0
  } catch (error) {
    UiMessage.error(error?.message || '获取标签列表失败')
  } finally {
    loading.value = false
  }
}

const handleSearch = () => {
  queryParams.current = 1
  getList()
}

const handleSizeChange = (val) => {
  queryParams.size = val
  getList()
}

const handleCurrentChange = (val) => {
  queryParams.current = val
  getList()
}

const openDialog = (row = null) => {
  if (row) {
    form.id = row.id
    form.name = row.name
  } else {
    form.id = null
    form.name = ''
  }
  dialogVisible.value = true
}

const resetForm = () => {
  formRef.value?.resetFields()
  form.id = null
  form.name = ''
}

const handleSubmit = () => {
  formRef.value?.validate(async (valid) => {
    if (!valid) {
      submitLoading.value = false
      return
    }
    submitLoading.value = true
    try {
      if (form.id) {
        await updateTag({ id: form.id, name: form.name })
        UiMessage.success('修改成功')
      } else {
        await createTag({ name: form.name })
        UiMessage.success('创建成功')
      }
      dialogVisible.value = false
      getList()
    } catch (error) {
      UiMessage.error(error?.message || '操作失败，请稍后重试')
    } finally {
      submitLoading.value = false
    }
  })
}

const handleDelete = (row) => {
  UiMessageBox.confirm(`确定要删除标签 "${row.name}" 吗？此操作不可逆。`, '警告', {
    confirmButtonText: '确定',
    cancelButtonText: '取消',
    type: 'warning'
  }).then(async () => {
    try {
      await deleteTag(row.id)
      UiMessage.success('删除成功')
      getList()
    } catch (error) {
      UiMessage.error(error?.message || '删除失败，请稍后重试')
    }
  }).catch(() => { })
}

onMounted(() => {
  getList()
})
</script>

<style lang="scss" scoped>
.tag-management {
  background-color: var(--bg-elevated);
  padding: 16px;
  border-radius: 12px;

  .pagination-container {
    margin-top: 16px;
    display: flex;
    justify-content: flex-end;
  }
}
</style>