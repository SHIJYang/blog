<template>
  <div class="category-management">
    <!-- 头部搜索与操作区 -->
    <div class="admin-filter-bar">
      <div class="admin-filter-controls">
        <UiInput v-model="queryParams.keyword" placeholder="搜索分类名称" clearable style="width: 260px;"
          @clear="handleSearch" @keyup.enter="handleSearch">
          <template #append>
            <UiButton :icon="Search" aria-label="搜索分类" @click="handleSearch" />
          </template>
        </UiInput>
      </div>
      <div class="admin-filter-actions">
        <UiverseCtaButton @click="openDialog()">新增分类</UiverseCtaButton>
      </div>
    </div>

    <!-- 数据表格 -->
    <UiTable :data="tableData" v-loading="loading" border style="width: 100%; margin-top: 16px;">
      <UiTableColumn prop="id" label="ID" width="100" align="center" />
      <UiTableColumn prop="name" label="分类名称" min-width="150" />
      <UiTableColumn prop="description" label="分类描述" min-width="250" show-overflow-tooltip />
      <UiTableColumn prop="createTime" label="创建时间" width="180" align="center" :formatter="timeCell" />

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
    <UiDialog v-model="dialogVisible" :title="form.id ? '编辑分类' : '新增分类'" width="500px" @closed="resetForm">
      <UiForm ref="formRef" :model="form" :rules="rules" label-width="80px">
        <UiFormItem label="名称" prop="name">
          <UiInput v-model="form.name" placeholder="名称" maxlength="50" show-word-limit />
        </UiFormItem>
        <UiFormItem label="描述" prop="description">
          <UiInput v-model="form.description" type="textarea" rows="3" placeholder="描述" maxlength="200"
            show-word-limit />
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
  getCategoryPage,
  createCategory,
  updateCategory,
  deleteCategory
} from '@/api/category'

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
  name: '',
  description: ''
})

const rules = {
  name: [{ required: true, message: '分类名称不能为空', trigger: 'blur' }]
}

const getList = async () => {
  loading.value = true
  try {
    const res = await getCategoryPage(queryParams)
    // 假设后端分页数据结构存放在 res.data 中，常见包装为 { records: [], total: 0 } 或直接返回 Page 对象
    tableData.value = res?.records || []
    total.value = res?.total || 0
  } catch (error) {
    // 异常已由拦截器处理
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
    form.description = row.description
  } else {
    form.id = null
    form.name = ''
    form.description = ''
  }
  dialogVisible.value = true
}

const resetForm = () => {
  formRef.value?.resetFields()
  form.id = null
  form.name = ''
  form.description = ''
}

const handleSubmit = () => {
  formRef.value?.validate(async (valid) => {
    if (!valid) return
    submitLoading.value = true
    try {
      if (form.id) {
        await updateCategory(form)
        UiMessage.success('修改成功')
      } else {
        await createCategory(form)
        UiMessage.success('创建成功')
      }
      dialogVisible.value = false
      getList()
    } catch (error) {
    } finally {
      submitLoading.value = false
    }
  })
}

const handleDelete = (row) => {
  UiMessageBox.confirm(`确定要删除分类 "${row.name}" 吗？此操作不可逆。`, '警告', {
    confirmButtonText: '确定',
    cancelButtonText: '取消',
    type: 'warning'
  }).then(async () => {
    try {
      await deleteCategory(row.id)
      UiMessage.success('删除成功')
      getList()
    } catch (error) { }
  }).catch(() => { })
}

onMounted(() => {
  getList()
})
</script>

<style lang="scss" scoped>
.category-management {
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