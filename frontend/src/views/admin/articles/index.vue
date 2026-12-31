<template>
  <div class="article-management">
    <!-- 头部筛选与操作区 -->
    <div class="admin-filter-bar">
      <div class="admin-filter-controls">
        <UiInput v-model="queryParams.keyword" placeholder="搜索文章标题" clearable style="width: 230px;"
          @clear="handleSearch" @keyup.enter="handleSearch">
          <template #append>
            <UiButton :icon="Search" aria-label="搜索文章" @click="handleSearch" />
          </template>
        </UiInput>

        <UiSelect v-model="queryParams.categoryId" placeholder="全部分类" clearable style="width: 140px;"
          @change="handleSearch">
          <UiOption v-for="item in categoryOptions" :key="item.id" :label="item.name" :value="item.id" />
        </UiSelect>

        <UiSelect v-model="queryParams.tagId" placeholder="全部标签" clearable style="width: 140px;"
          @change="handleSearch">
          <UiOption v-for="item in tagOptions" :key="item.id" :label="item.name" :value="item.id" />
        </UiSelect>

        <UiSelect v-model="queryParams.status" placeholder="全部状态" clearable style="width: 120px;"
          @change="handleSearch">
          <UiOption label="草稿" :value="0" />
          <UiOption label="已发布" :value="1" />
        </UiSelect>
      </div>

      <div class="admin-filter-actions">
        <UiverseCtaButton @click="goWritePage()">撰写文章</UiverseCtaButton>
      </div>
    </div>

    <!-- 数据表格 -->
    <UiTable :data="tableData" v-loading="loading" border style="width: 100%; margin-top: 16px;">
      <UiTableColumn prop="id" label="ID" width="80" align="center" />

      <UiTableColumn prop="title" label="标题" min-width="200" show-overflow-tooltip />

      <UiTableColumn label="封面" width="120" align="center">
        <template #default="scope">
          <UiImage v-if="scope.row.coverImage" style="width: 80px; height: 45px; border-radius: 4px;"
            :src="scope.row.coverImage" fit="cover" />
          <span v-else class="text-secondary">无</span>
        </template>
      </UiTableColumn>

      <UiTableColumn label="状态" width="100" align="center">
        <template #default="scope">
          <UiTag :type="scope.row.status === 1 ? 'success' : 'info'">
            {{ scope.row.status === 1 ? '已发布' : '草稿' }}
          </UiTag>
        </template>
      </UiTableColumn>

      <UiTableColumn label="投影来源" width="130" align="center">
        <template #default="scope">
          <UiTooltip v-if="scope.row.needsReview === 1"
            content="记忆已修改，但这篇文章被人工编辑过，未自动覆盖，待人工合并"
            placement="top">
            <UiTag type="danger" size="small">待合并</UiTag>
          </UiTooltip>
          <UiTooltip v-else-if="scope.row.sourceMemoryId"
            content="由拾光记忆投影而来，改记忆会同步本文章"
            placement="top">
            <UiTag type="info" size="small">记忆投影</UiTag>
          </UiTooltip>
          <span v-else class="text-secondary">-</span>
        </template>
      </UiTableColumn>

      <UiTableColumn label="评论" width="100" align="center">
        <template #default="scope">
          <UiTag :type="scope.row.allowComment === 1 ? 'success' : 'danger'">
            {{ scope.row.allowComment === 1 ? '允许' : '禁用' }}
          </UiTag>
        </template>
      </UiTableColumn>

      <UiTableColumn prop="createTime" label="发布时间" width="180" align="center" :formatter="timeCell" />

      <UiTableColumn label="操作" width="180" align="center" fixed="right">
        <template #default="scope">
          <!-- 2. 修改为携带 ID 跳转到编辑文章页面 -->
          <UiButton size="small" text :icon="Edit" @click="goWritePage(scope.row.id)">
            编辑
          </UiButton>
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
  </div>
</template>

<script setup>
import { ref, reactive, onMounted, computed } from 'vue'
import { useRouter } from 'vue-router'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Edit, Delete, Search } from '@/components/ui/icons'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import { formatDateTime } from '@/utils/format'
// 导入 Pinia Store
import { useArticleStore } from '@/stores/article'
import { storeToRefs } from 'pinia'

// 表格时间列：后端可能给带 Z 的 UTC 串，统一按北京时间展示
const timeCell = (row, column, cellValue) => formatDateTime(cellValue) || '-'

const articleStore = useArticleStore()
const { publicCategories: categoryOptions, publicTags: tagOptions } = storeToRefs(articleStore)

const router = useRouter()

// 将 store 中的 adminArticles 别名定义为 tableData
const { adminArticles: tableData, adminPagination } = storeToRefs(articleStore)

// 使用计算属性获取文章总数
const total = computed(() => adminPagination.value.total)

const loading = ref(false)

// 列表查询条件
const queryParams = reactive({
  current: 1,
  size: 10,
  keyword: '',
  categoryId: null,
  tagId: null,
  status: null
})

// 分类/标签由 store.initPublicMeta() 全局缓存，此处无需再次请求

// 获取列表数据
const getList = async () => {
  loading.value = true
  try {
    await articleStore.fetchAdminArticles(queryParams)
  } catch (error) {
    console.error('获取文章列表失败:', error)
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

// 4. 重构跳转逻辑：代替原 openDrawer 方法
const goWritePage = (id = null) => {
  if (id) {
    // 编辑：携带文章 ID 跳转
    router.push({ name: 'WriteArticle', query: { id } })
  } else {
    // 新增：直接跳转
    router.push({ name: 'WriteArticle' })
  }
}

// 删除文章
const handleDelete = (row) => {
  UiMessageBox.confirm(`确定要彻底删除文章 "${row.title}" 吗？此操作无法恢复。`, '删除警告', {
    confirmButtonText: '确定',
    cancelButtonText: '取消',
    type: 'warning'
  }).then(async () => {
    try {
      await articleStore.removeArticle(row.id)
      UiMessage.success('文章已删除')
      getList()
    } catch (error) {
      console.error('删除文章失败:', error)
    }
  }).catch(() => { })
}

onMounted(async () => {
  // 分类/标签已在 App.vue 全局初始化
  getList()
})
</script>

<style lang="scss" scoped>
.article-management {
  background-color: var(--bg-elevated);
  padding: 16px;
  border-radius: 12px;

  .text-secondary {
    color: var(--text-muted);
    font-size: 14px;
  }

  .pagination-container {
    margin-top: 16px;
    display: flex;
    justify-content: flex-end;
  }
}
</style>