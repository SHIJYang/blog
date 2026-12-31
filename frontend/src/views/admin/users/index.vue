<template>
  <div class="user-management">
    <div class="admin-filter-bar">
      <div class="admin-filter-controls">
        <UiInput v-model="queryParams.keyword" placeholder="搜索用户名或昵称" clearable style="width: 260px;"
          @clear="handleSearch" @keyup.enter="handleSearch">
          <template #append>
            <UiButton :icon="Search" aria-label="搜索用户" @click="handleSearch" />
          </template>
        </UiInput>
      </div>
      <div class="admin-filter-actions">
        <UiverseCtaButton @click="openDialog()">添加用户</UiverseCtaButton>
      </div>
    </div>

    <!-- 表格区 -->
    <UiTable :data="tableData" v-loading="loading" border style="width: 100%; margin-top: 16px;">
      <UiTableColumn label="头像" width="80" align="center">
        <template #default="scope">
          <UiAvatar :src="scope.row.avatar" :size="40">
            {{ scope.row.nickname?.charAt(0) }}
          </UiAvatar>
        </template>
      </UiTableColumn>
      <UiTableColumn prop="id" label="ID" width="80" align="center" />
      <UiTableColumn prop="username" label="用户名" width="150" />
      <UiTableColumn prop="nickname" label="昵称" width="150" />
      <UiTableColumn prop="email" label="邮箱" min-width="180" show-overflow-tooltip />
      <UiTableColumn prop="role" label="角色" width="120" align="center">
        <template #default="scope">
          <UiTag :type="scope.row.role === 'ADMIN' ? 'danger' : (scope.row.role === 'AUTHOR' ? 'warning' : 'success')">
            {{ scope.row.role === 'ADMIN' ? '系统管理员' : (scope.row.role === 'AUTHOR' ? '作者' : '读者') }}
          </UiTag>
        </template>
      </UiTableColumn>

      <UiTableColumn label="状态" width="110" align="center">
        <template #default="scope">
          <UiTooltip v-if="isLockedRow(scope.row)" content="连续登录失败触发临时锁定，可编辑用户重置密码解锁" placement="top">
            <UiTag type="warning">锁定中</UiTag>
          </UiTooltip>
          <UiTag v-else :type="scope.row.status === 1 ? 'success' : 'info'">
            {{ scope.row.status === 1 ? '正常' : '禁用' }}
          </UiTag>
        </template>
      </UiTableColumn>

      <UiTableColumn prop="createTime" label="创建时间" width="180" align="center" :formatter="timeCell" />

      <UiTableColumn prop="lastLoginTime" label="最后登录" width="180" align="center" :formatter="timeCell" />

      <UiTableColumn label="操作" width="180" align="center" fixed="right">
        <template #default="scope">
          <UiButton size="small" text :icon="Edit" @click="openDialog(scope.row)">编辑</UiButton>
          <UiButton size="small" text type="danger" :icon="Delete" :disabled="scope.row.username === authStore.username"
            @click="handleDelete(scope.row)">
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

    <!-- 新增/编辑弹窗 -->
    <UiDialog v-model="dialogVisible" :title="form.id ? '编辑用户资料' : '添加系统用户'" width="550px" @closed="resetForm">
      <UiForm ref="formRef" :model="form" :rules="rules" label-width="100px">
        <UiFormItem label="头像" prop="avatar">
          <div class="avatar-wrapper">
            <UiAvatar :src="form.avatar" :size="80" class="preview-avatar">
              {{ form.nickname?.charAt(0) }}
            </UiAvatar>
            <div class="avatar-input">
              <UiInput v-model="form.avatar" placeholder="头像 URL" clearable />
            </div>
          </div>
        </UiFormItem>

        <UiFormItem label="用户名" prop="username">
          <UiInput v-model="form.username" :disabled="!!form.id" placeholder="用户名" />
        </UiFormItem>

        <UiFormItem label="密码" prop="password">
          <UiInput v-model="form.password" type="password" show-password maxlength="20"
            :placeholder="form.id ? '留空不修改' : '8-20 位字母+数字'" />
        </UiFormItem>

        <UiFormItem label="用户昵称" prop="nickname">
          <UiInput v-model="form.nickname" placeholder="昵称" />
        </UiFormItem>

        <UiFormItem label="邮箱地址" prop="email">
          <UiInput v-model="form.email" placeholder="邮箱" />
        </UiFormItem>

        <UiFormItem label="系统角色" prop="role">
          <UiSelect v-model="form.role" style="width: 100%;" :disabled="isEditingSelf">
            <UiOption label="系统管理员 (ADMIN)" value="ADMIN" />
            <UiOption label="作者 (AUTHOR)" value="AUTHOR" />
            <UiOption label="读者 (READER)" value="READER" />
          </UiSelect>
        </UiFormItem>

        <UiFormItem label="使用状态" prop="status">
          <UiRadioGroup v-model="form.status" :disabled="isEditingSelf">
            <UiRadio :value="1">启用</UiRadio>
            <UiRadio :value="0">锁定禁用</UiRadio>
          </UiRadioGroup>
        </UiFormItem>
      </UiForm>
      <template #footer>
        <span class="dialog-footer">
          <UiButton @click="dialogVisible = false">取消</UiButton>
          <UiverseCtaButton :loading="submitLoading" @click="handleSubmit">保存</UiverseCtaButton>
        </span>
      </template>
    </UiDialog>
  </div>
</template>

<script setup>
import { ref, reactive, onMounted, computed } from 'vue'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Plus, Edit, Delete, Search } from '@/components/ui/icons'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import { getUserPage, createUser, updateUser, deleteUser, getUserById } from '@/api/user'
import { formatDateTime } from '@/utils/format'
import { useAuthStore } from '@/stores/auth'

// 表格时间列：后端可能给带 Z 的 UTC 串，统一按北京时间展示
const timeCell = (row, column, cellValue) => formatDateTime(cellValue) || '-'

const authStore = useAuthStore()

/** 正在编辑的是不是自己：角色/状态不能自改，避免把自己锁在后台外 */
const isEditingSelf = computed(
  () => !!form.id && !!form.username && form.username === authStore.username
)

/** 是否处于登录失败锁定中 */
const isLockedRow = (row) => {
  if (!row?.loginLockedUntil) return false
  const until = new Date(row.loginLockedUntil).getTime()
  return Number.isFinite(until) && until > Date.now()
}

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
  username: '',
  password: '',
  nickname: '',
  email: '',
  avatar: '',      // 头像URL
  role: 'READER',
  status: 1
})

const rules = {
  username: [{ required: true, message: '用户名不能为空', trigger: 'blur' }],
  nickname: [{ required: true, message: '昵称不能为空', trigger: 'blur' }],
  email: [
    { required: true, message: '邮箱地址不能为空', trigger: 'blur' },
    { type: 'email', message: '邮箱格式不规范', trigger: 'blur' }
  ]
}

const getList = async () => {
  loading.value = true
  try {
    const res = await getUserPage(queryParams)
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

const openDialog = async (row = null) => {
  if (row) {
    try {
      const res = await getUserById(row.id)
      const detail = res || {}
      form.id = detail.id
      form.username = detail.username
      form.password = ''
      form.nickname = detail.nickname
      form.email = detail.email
      form.avatar = detail.avatar || ''  // 赋值头像URL
      form.role = detail.role
      form.status = detail.status
    } catch (e) { }
  } else {
    form.id = null
    form.username = ''
    form.password = ''
    form.nickname = ''
    form.email = ''
    form.avatar = ''   // 清空头像
    form.role = 'READER'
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

    // 如果是新建，必须填密码
    if (!form.id && !form.password) {
      UiMessage.warning('新用户必须设置初始密码')
      return
    }

    // 填了密码就按统一策略校验（新增初始密码 / 重置密码都走这里）
    if (form.password && !/^(?=.*[A-Za-z])(?=.*\d).{8,20}$/.test(form.password)) {
      UiMessage.warning('密码需 8-20 位，且同时包含字母和数字')
      return
    }

    submitLoading.value = true
    try {
      if (form.id) {
        await updateUser(form)
        UiMessage.success('用户资料更新成功')
      } else {
        await createUser(form)
        UiMessage.success('用户创建成功')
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
  UiMessageBox.confirm(`确定要注销并删除该账户 "${row.username}" 吗？`, '删除警告', {
    confirmButtonText: '确定删除',
    cancelButtonText: '取消',
    type: 'danger'
  }).then(async () => {
    try {
      await deleteUser(row.id)
      UiMessage.success('用户已被永久移除')
      getList()
    } catch (error) { }
  }).catch(() => { })
}

onMounted(() => {
  getList()
})
</script>

<style lang="scss" scoped>
.user-management {
  background-color: var(--bg-elevated);
  padding: 16px;
  border-radius: 12px;

  .pagination-container {
    margin-top: 16px;
    display: flex;
    justify-content: flex-end;
  }

  // 表单项下方的说明文字
  .field-hint {
    display: block;
    margin-top: 4px;
    font-size: 12px;
    line-height: 1.5;
    color: var(--text-muted);
  }

  // 头像相关样式
  .avatar-wrapper {
    display: flex;
    gap: 16px;
    align-items: flex-start;

    .preview-avatar {
      flex-shrink: 0;
      border: 1px solid var(--border);
    }

    .avatar-input {
      flex: 1;

      .avatar-tip {
        font-size: 12px;
        color: var(--text-muted);
        margin-top: 8px;
        line-height: 1.4;
      }
    }
  }
}
</style>