<template>
  <div class="link-management">
    <!-- 头部搜索与操作 -->
    <div class="admin-filter-bar">
      <div class="admin-filter-controls">
        <UiInput v-model="queryParams.keyword" placeholder="搜索友链名称" clearable style="width: 260px;" @clear="handleSearch"
          @keyup.enter="handleSearch">
          <template #append>
            <UiButton :icon="Search" aria-label="搜索友链" @click="handleSearch" />
          </template>
        </UiInput>
      </div>
      <div class="admin-filter-actions">
        <UiverseCtaButton @click="openDialog()">新增友链</UiverseCtaButton>
      </div>
    </div>

    <!-- 表格展示 -->
    <UiTable :data="tableData" v-loading="loading" border style="width: 100%; margin-top: 16px;">
      <UiTableColumn prop="id" label="ID" width="80" align="center" />
      <UiTableColumn prop="name" label="网站名称" width="150" />

      <UiTableColumn label="Logo" width="100" align="center">
        <template #default="scope">
          <UiImage v-if="scope.row.logo" style="width: 40px; height: 40px; border-radius: 50%;" :src="scope.row.logo"
            fit="cover" />
          <span v-else>-</span>
        </template>
      </UiTableColumn>

      <UiTableColumn prop="url" label="链接网址" min-width="180" show-overflow-tooltip />
      <UiTableColumn prop="description" label="网站简介" min-width="200" show-overflow-tooltip />
      <UiTableColumn prop="sort" label="排序" width="80" align="center" />

      <UiTableColumn label="状态" width="100" align="center">
        <template #default="scope">
          <UiTag :type="scope.row.status === 1 ? 'success' : 'info'">
            {{ scope.row.status === 1 ? '显示' : '隐藏' }}
          </UiTag>
        </template>
      </UiTableColumn>

      <UiTableColumn label="操作" width="180" align="center" fixed="right">
        <template #default="scope">
          <UiButton size="small" text :icon="Edit" @click="openDialog(scope.row)">编辑</UiButton>
          <UiButton size="small" text type="danger" :icon="Delete" @click="handleDelete(scope.row)">
            删除
          </UiButton>
        </template>
      </UiTableColumn>
    </UiTable>

    <!-- 分页 -->
    <div class="pagination-container">
      <UiPagination v-model:current-page="queryParams.current" v-model:page-size="queryParams.size"
        :page-sizes="[10, 20, 50]" layout="total, sizes, prev, pager, next, jumper" :total="total"
        @size-change="handleSizeChange" @current-change="handleCurrentChange" />
    </div>

    <!-- 弹窗 -->
    <UiDialog v-model="dialogVisible" :title="form.id ? '编辑友情链接' : '新增友情链接'" width="500px" @closed="resetForm">
      <UiForm ref="formRef" :model="form" :rules="rules" label-width="100px">
        <UiFormItem label="网站名称" prop="name">
          <UiInput v-model="form.name" placeholder="网站名称" />
        </UiFormItem>

        <UiFormItem label="链接网址" prop="url">
          <UiInput v-model="form.url" placeholder="https://" />
        </UiFormItem>

        <UiFormItem label="Logo 图标" prop="logo">
          <UiInput v-model="form.logo" placeholder="Logo URL" />
        </UiFormItem>

        <UiFormItem label="简介描述" prop="description">
          <UiInput v-model="form.description" type="textarea" rows="2" placeholder="简介" />
        </UiFormItem>

        <UiFormItem label="排列序号" prop="sort">
          <UiInputNumber v-model="form.sort" :min="1" />
        </UiFormItem>

        <UiFormItem label="发布状态" prop="status">
          <UiRadioGroup v-model="form.status">
            <UiRadio :value="1">显示</UiRadio>
            <UiRadio :value="0">隐藏</UiRadio>
          </UiRadioGroup>
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="dialogVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="submitLoading" @click="handleSubmit">确认</UiverseCtaButton>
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
import { getLinkPage, createLink, updateLink, deleteLink } from '@/api/link'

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
  url: '',
  logo: '',
  description: '',
  sort: 1,
  status: 1
})

const rules = {
  name: [{ required: true, message: '链接名称不能为空', trigger: 'blur' }],
  url: [
    { required: true, message: '链接地址不能为空', trigger: 'blur' },
    { type: 'url', message: '请输入正确的URL格式', trigger: 'blur' }
  ],
  sort: [{ required: true, message: '排列顺序必填', trigger: 'blur' }],
  status: [{ required: true, message: '状态必选', trigger: 'change' }]
}

const getList = async () => {
  loading.value = true
  try {
    const res = await getLinkPage(queryParams)
    tableData.value = res?.records || []
    total.value = res?.total || 0
  } catch (error) {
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
    form.url = row.url
    form.logo = row.logo || ''
    form.description = row.description || ''
    form.sort = row.sort
    form.status = row.status
  } else {
    form.id = null
    form.name = ''
    form.url = ''
    form.logo = ''
    form.description = ''
    form.sort = 10
    form.status = 1
  }
  dialogVisible.value = true
}

const resetForm = () => {
  formRef.value?.resetFields()
}

const handleSubmit = () => {
  formRef.value?.validate(async (valid) => {
    if (!valid) return
    submitLoading.value = true
    try {
      if (form.id) {
        await updateLink(form)
        UiMessage.success('友链更新成功')
      } else {
        await createLink(form)
        UiMessage.success('友链添加成功')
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
  UiMessageBox.confirm(`确定要移除友链 "${row.name}" 吗？`, '移除确认', {
    confirmButtonText: '移除',
    cancelButtonText: '取消',
    type: 'warning'
  }).then(async () => {
    try {
      await deleteLink(row.id)
      UiMessage.success('友链已成功下线')
      getList()
    } catch (error) { }
  }).catch(() => { })
}

onMounted(() => {
  getList()
})
</script>

<style lang="scss" scoped>
.link-management {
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