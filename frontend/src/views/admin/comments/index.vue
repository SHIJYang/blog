<template>
  <div class="comment-management">
    <!-- 头部筛选 -->
    <div class="admin-filter-bar">
      <div class="admin-filter-controls">
        <UiInput v-model="queryParams.keyword" placeholder="搜索昵称或内容" clearable style="width: 230px;"
          @clear="handleSearch" @keyup.enter="handleSearch">
          <template #append>
            <UiButton :icon="Search" aria-label="搜索评论" @click="handleSearch" />
          </template>
        </UiInput>

        <UiSelect v-model="queryParams.status" placeholder="全部状态" clearable style="width: 140px;"
          @change="handleSearch">
          <UiOption label="待审核" :value="0" />
          <UiOption label="已通过" :value="1" />
          <UiOption label="未通过" :value="2" />
        </UiSelect>
      </div>
    </div>

    <!-- 数据表格 -->
    <UiTable :data="tableData" v-loading="loading" border style="width: 100%; margin-top: 16px;">
      <UiTableColumn prop="id" label="ID" width="80" align="center" />
      <UiTableColumn prop="nickname" label="昵称" width="120" show-overflow-tooltip />
      <UiTableColumn prop="email" label="邮箱" width="150" show-overflow-tooltip />
      <UiTableColumn prop="articleId" label="文章ID" width="150" show-overflow-tooltip />
      <UiTableColumn prop="content" label="评论正文" min-width="250" show-overflow-tooltip />

      <UiTableColumn label="状态" width="100" align="center">
        <template #default="scope">
          <UiTag :type="getStatusType(scope.row.status)">
            {{ getStatusLabel(scope.row.status) }}
          </UiTag>
        </template>
      </UiTableColumn>

      <UiTableColumn prop="createTime" label="时间" width="180" align="center" :formatter="timeCell" />

      <UiTableColumn label="审核操作" width="180" align="center">
        <template #default="scope">
          <UiButton v-if="scope.row.status !== 1" size="small" type="success" text :icon="Check"
            @click="handleStatusUpdate(scope.row, 1)">
            通过
          </UiButton>
          <UiButton v-if="scope.row.status !== 2" size="small" type="warning" text :icon="Close"
            @click="handleStatusUpdate(scope.row, 2)">
            驳回
          </UiButton>
        </template>
      </UiTableColumn>

      <UiTableColumn label="管理" width="100" align="center" fixed="right">
        <template #default="scope">
          <UiButton size="small" type="danger" text :icon="Delete" @click="handleDelete(scope.row)">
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
  </div>
</template>

<script setup>
import { ref, reactive, onMounted } from 'vue'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Search, Delete, Check, Close } from '@/components/ui/icons'
import { getCommentPage, updateCommentStatus, deleteComment } from '@/api/comment'
import { formatDateTime } from '@/utils/format'

// 表格时间列：后端可能给带 Z 的 UTC 串，统一按北京时间展示
const timeCell = (row, column, cellValue) => formatDateTime(cellValue) || '-'

const loading = ref(false)
const tableData = ref([])
const total = ref(0)

const queryParams = reactive({
  current: 1,
  size: 10,
  keyword: '',
  status: null
})

const getList = async () => {
  loading.value = true
  try {
    const res = await getCommentPage(queryParams)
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

const getStatusType = (status) => {
  if (status === 1) return 'success'
  if (status === 2) return 'danger'
  return 'info'
}

const getStatusLabel = (status) => {
  if (status === 1) return '已通过'
  if (status === 2) return '未通过'
  return '待审核'
}

// 快速审核修改评论状态
const handleStatusUpdate = async (row, status) => {
  const statusName = status === 1 ? '通过' : '驳回'
  try {
    await updateCommentStatus(row.id, status)
    UiMessage.success(`已${statusName}该评论`)
    getList()
  } catch (error) { }
}

const handleDelete = (row) => {
  UiMessageBox.confirm('确定要永久删除此条评论吗？此操作不可撤销。', '删除确认', {
    confirmButtonText: '确定',
    cancelButtonText: '取消',
    type: 'warning'
  }).then(async () => {
    try {
      await deleteComment(row.id)
      UiMessage.success('评论删除成功')
      getList()
    } catch (error) { }
  }).catch(() => { })
}

onMounted(() => {
  getList()
})
</script>

<style lang="scss" scoped>
.comment-management {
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