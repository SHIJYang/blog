<template>
  <div class="profile-page" v-loading="loading">
    <div class="page-head">
      <h2>个人中心</h2>
      <p>管理你的公开资料与登录密码。用户名与角色由管理员维护，这里不可修改。</p>
    </div>

    <el-row :gutter="20">
      <!-- 基本资料 -->
      <el-col :xs="24" :lg="14">
        <el-card shadow="never" class="panel">
          <template #header><span class="panel-title">基本资料</span></template>

          <div class="avatar-row">
            <el-avatar :size="72" :src="form.avatar || undefined" class="avatar">
              {{ avatarText }}
            </el-avatar>
            <div class="avatar-actions">
              <el-upload
                :show-file-list="false"
                :http-request="handleAvatarUpload"
                accept="image/*"
                :disabled="avatarUploading"
              >
                <el-button :loading="avatarUploading" size="small">更换头像</el-button>
              </el-upload>
              <el-button v-if="form.avatar" size="small" text type="danger" @click="form.avatar = ''">
                移除
              </el-button>
              <p class="avatar-hint">支持 jpg / png / webp，建议 200×200 以上</p>
            </div>
          </div>

          <el-form :model="form" label-position="top">
            <el-form-item label="用户名">
              <el-input :model-value="userInfo?.username" disabled />
              <span class="field-hint">登录凭据，如需修改请联系管理员</span>
            </el-form-item>

            <el-form-item label="昵称">
              <el-input v-model="form.nickname" maxlength="50" show-word-limit placeholder="展示在文章与评论中" />
            </el-form-item>

            <el-form-item label="邮箱">
              <el-input v-model="form.email" maxlength="100" placeholder="用于接收通知" />
            </el-form-item>

            <el-button type="primary" :loading="saving" @click="handleSaveProfile">保存资料</el-button>
          </el-form>
        </el-card>
      </el-col>

      <!-- 安全 + 账号信息 -->
      <el-col :xs="24" :lg="10">
        <el-card shadow="never" class="panel">
          <template #header><span class="panel-title">修改密码</span></template>

          <el-form ref="pwdFormRef" :model="pwdForm" :rules="pwdRules" label-position="top">
            <el-form-item label="原密码" prop="oldPassword">
              <el-input v-model="pwdForm.oldPassword" type="password" show-password autocomplete="current-password" />
            </el-form-item>
            <el-form-item label="新密码" prop="newPassword">
              <el-input v-model="pwdForm.newPassword" type="password" show-password maxlength="20"
                autocomplete="new-password" placeholder="8-20 位，需含字母和数字" />
            </el-form-item>
            <el-form-item label="确认新密码" prop="confirmPassword">
              <el-input v-model="pwdForm.confirmPassword" type="password" show-password maxlength="20"
                autocomplete="new-password" />
            </el-form-item>

            <el-button type="primary" :loading="pwdSaving" @click="handleChangePassword">更新密码</el-button>
            <p class="field-hint">修改后其它端（拾光 / 发布器）已有的登录状态仍然有效，下次登录请使用新密码。</p>
          </el-form>
        </el-card>

        <el-card shadow="never" class="panel">
          <template #header><span class="panel-title">账号信息</span></template>
          <div class="meta-row"><span>角色</span><el-tag size="small" :type="roleTagType">{{ roleLabel }}</el-tag></div>
          <div class="meta-row"><span>注册时间</span><b>{{ formatDateTime(userInfo?.createTime) || '-' }}</b></div>
          <div class="meta-row"><span>上次登录</span><b>{{ formatDateTime(userInfo?.lastLoginTime) || '-' }}</b></div>
        </el-card>
      </el-col>
    </el-row>
  </div>
</template>

<script setup>
import { computed, onMounted, reactive, ref } from 'vue'
import { ElMessage } from 'element-plus'
import { useAuthStore } from '@/stores/auth'
import { uploadImage } from '@/api/upload'
import { formatDateTime } from '@/utils/format'

const authStore = useAuthStore()

const loading = ref(false)
const saving = ref(false)
const pwdSaving = ref(false)
const avatarUploading = ref(false)
const pwdFormRef = ref(null)

const userInfo = computed(() => authStore.userInfo)

const form = reactive({
  nickname: '',
  email: '',
  avatar: ''
})

const pwdForm = reactive({
  oldPassword: '',
  newPassword: '',
  confirmPassword: ''
})

// 与后端 services/user.ts 的策略一致：8-20 位 + 字母数字组合
const pwdRules = {
  oldPassword: [{ required: true, message: '请输入原密码', trigger: 'blur' }],
  newPassword: [
    { required: true, message: '请输入新密码', trigger: 'blur' },
    { min: 8, max: 20, message: '密码需 8-20 位', trigger: 'blur' },
    {
      pattern: /^(?=.*[A-Za-z])(?=.*\d).+$/,
      message: '需同时包含字母和数字',
      trigger: 'blur'
    }
  ],
  confirmPassword: [
    { required: true, message: '请再次输入新密码', trigger: 'blur' },
    {
      validator: (_rule, value, callback) => {
        if (value !== pwdForm.newPassword) callback(new Error('两次输入不一致'))
        else callback()
      },
      trigger: 'blur'
    }
  ]
}

const avatarText = computed(() => {
  const name = userInfo.value?.nickname || userInfo.value?.username || ''
  return name ? name.slice(0, 1).toUpperCase() : '?'
})

const roleLabel = computed(() => {
  const map = { ADMIN: '管理员', AUTHOR: '作者', READER: '读者' }
  return map[userInfo.value?.role] || userInfo.value?.role || ''
})

const roleTagType = computed(() => {
  const map = { ADMIN: 'danger', AUTHOR: 'warning', READER: 'info' }
  return map[userInfo.value?.role] || 'info'
})

function fillForm() {
  form.nickname = userInfo.value?.nickname || ''
  form.email = userInfo.value?.email || ''
  form.avatar = userInfo.value?.avatar || ''
}

// 上传头像：复用后端 /api/upload/image，返回结构兼容 picui 的多种字段名
async function handleAvatarUpload(options) {
  const file = options?.file
  if (!file) return
  avatarUploading.value = true
  try {
    const res = await uploadImage(file, 0)
    const url =
      res?.url ||
      res?.data?.url ||
      res?.data?.links?.url ||
      res?.data?.thumbnail_url ||
      ''
    if (!url) throw new Error('上传成功但未返回图片地址')
    form.avatar = url
    ElMessage.success('头像已上传，记得点保存')
  } catch (err) {
    ElMessage.error(err?.message || '头像上传失败')
  } finally {
    avatarUploading.value = false
  }
}

async function handleSaveProfile() {
  if (!form.nickname.trim()) {
    ElMessage.warning('昵称不能为空')
    return
  }
  saving.value = true
  try {
    await authStore.updateProfile({
      nickname: form.nickname.trim(),
      email: form.email.trim(),
      avatar: form.avatar || ''
    })
    ElMessage.success('资料已更新')
    fillForm()
  } catch (err) {
    ElMessage.error(err?.message || '保存失败')
  } finally {
    saving.value = false
  }
}

async function handleChangePassword() {
  const valid = await pwdFormRef.value?.validate().catch(() => false)
  if (!valid) return
  pwdSaving.value = true
  try {
    await authStore.changePassword({
      oldPassword: pwdForm.oldPassword,
      newPassword: pwdForm.newPassword
    })
    ElMessage.success('密码修改成功')
    pwdForm.oldPassword = ''
    pwdForm.newPassword = ''
    pwdForm.confirmPassword = ''
    pwdFormRef.value?.clearValidate()
  } catch (err) {
    ElMessage.error(err?.message || '修改失败')
  } finally {
    pwdSaving.value = false
  }
}

onMounted(async () => {
  loading.value = true
  try {
    await authStore.fetchMe()
  } catch {
    ElMessage.error('加载个人信息失败')
  } finally {
    fillForm()
    loading.value = false
  }
})
</script>

<style scoped lang="scss">
.profile-page {
  .page-head {
    margin-bottom: 16px;

    h2 {
      margin: 0 0 6px;
      font-size: 1.25rem;
      font-weight: 700;
      color: var(--text-primary);
    }

    p {
      margin: 0;
      font-size: 0.85rem;
      color: var(--text-secondary);
    }
  }

  .panel {
    border-radius: 12px;
    margin-bottom: 20px;

    .panel-title {
      font-weight: 700;
    }
  }

  .avatar-row {
    display: flex;
    align-items: center;
    gap: 16px;
    margin-bottom: 20px;

    .avatar {
      background-color: var(--el-color-primary);
      color: #fff;
      font-size: 1.4rem;
      flex-shrink: 0;
    }

    .avatar-actions {
      display: flex;
      flex-direction: column;
      align-items: flex-start;
      gap: 6px;
    }

    .avatar-hint {
      margin: 0;
      font-size: 0.75rem;
      color: var(--text-muted);
    }
  }

  .field-hint {
    font-size: 0.75rem;
    color: var(--text-muted);
    line-height: 1.6;
  }

  .meta-row {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 8px 0;
    font-size: 0.875rem;
    border-bottom: 1px dashed var(--el-border-color-lighter);

    &:last-child {
      border-bottom: none;
    }

    span {
      color: var(--text-secondary);
    }
  }
}
</style>
