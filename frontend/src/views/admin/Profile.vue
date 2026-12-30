<template>
  <div class="profile-page" v-loading="loading">
    <UiRow :gutter="20">
      <!-- 基本资料 -->
      <UiCol :xs="24" :lg="14">
        <UiCard shadow="never" class="panel">
          <template #header><span class="panel-title">基本资料</span></template>

          <div class="avatar-row">
            <UiAvatar :size="72" :src="form.avatar || undefined" class="avatar">
              {{ avatarText }}
            </UiAvatar>
            <div class="avatar-actions">
              <UiUpload
                :show-file-list="false"
                :http-request="handleAvatarUpload"
                accept="image/*"
                :disabled="avatarUploading"
              >
                <UiButton :loading="avatarUploading" size="small">更换头像</UiButton>
              </UiUpload>
              <UiButton v-if="form.avatar" size="small" text type="danger" @click="form.avatar = ''">
                移除
              </UiButton>
            </div>
          </div>

          <UiForm :model="form" label-position="top">
            <UiFormItem label="用户名">
              <UiInput :model-value="userInfo?.username" disabled />
            </UiFormItem>

            <UiFormItem label="昵称">
              <UiInput v-model="form.nickname" maxlength="50" show-word-limit placeholder="昵称" />
            </UiFormItem>

            <UiFormItem label="邮箱">
              <UiInput v-model="form.email" maxlength="100" placeholder="邮箱" />
            </UiFormItem>

            <UiverseCtaButton :loading="saving" @click="handleSaveProfile">保存资料</UiverseCtaButton>
          </UiForm>
        </UiCard>
      </UiCol>

      <!-- 安全 + 账号信息 -->
      <UiCol :xs="24" :lg="10">
        <UiCard shadow="never" class="panel">
          <template #header><span class="panel-title">修改密码</span></template>

          <UiForm ref="pwdFormRef" :model="pwdForm" :rules="pwdRules" label-position="top">
            <UiFormItem label="原密码" prop="oldPassword">
              <UiInput v-model="pwdForm.oldPassword" type="password" show-password autocomplete="current-password" />
            </UiFormItem>
            <UiFormItem label="新密码" prop="newPassword">
              <UiInput v-model="pwdForm.newPassword" type="password" show-password maxlength="20"
                autocomplete="new-password" placeholder="8-20 位字母+数字" />
            </UiFormItem>
            <UiFormItem label="确认新密码" prop="confirmPassword">
              <UiInput v-model="pwdForm.confirmPassword" type="password" show-password maxlength="20"
                autocomplete="new-password" />
            </UiFormItem>

            <UiverseCtaButton :loading="pwdSaving" @click="handleChangePassword">更新密码</UiverseCtaButton>
          </UiForm>
        </UiCard>

        <UiCard shadow="never" class="panel">
          <template #header><span class="panel-title">账号信息</span></template>
          <div class="meta-row"><span>角色</span><UiTag size="small" :type="roleTagType">{{ roleLabel }}</UiTag></div>
          <div class="meta-row"><span>注册时间</span><b>{{ formatDateTime(userInfo?.createTime) || '-' }}</b></div>
          <div class="meta-row"><span>上次登录</span><b>{{ formatDateTime(userInfo?.lastLoginTime) || '-' }}</b></div>
        </UiCard>
      </UiCol>
    </UiRow>

    <UiCard shadow="never" class="panel persona-panel">
      <template #header>
        <span class="panel-title">AI 性格人设</span>
      </template>

      <div v-loading="personaLoading" class="persona-grid">
        <UiButton
          v-for="persona in personas"
          :key="persona.code"
          class="persona-option"
          :class="{ 'is-active': persona.code === activePersona }"
          :disabled="personaSaving"
          @click="choosePersona(persona)"
        >
          <span class="persona-option__head">
            <strong>{{ persona.name }}</strong>
            <UiTag v-if="persona.code === activePersona" size="small" effect="dark">当前</UiTag>
          </span>
          <span class="persona-option__desc">{{ persona.description || '—' }}</span>
        </UiButton>
        <UiEmpty
          v-if="!personaLoading && personas.length === 0"
          description="暂无可用人设"
          :image-size="52"
        />
      </div>
    </UiCard>
  </div>
</template>

<script setup>
import { computed, onMounted, reactive, ref } from 'vue'
import { UiMessage } from '@/components/ui/feedback'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import { useAuthStore } from '@/stores/auth'
import { uploadImage } from '@/api/upload'
import { getAiPersonas, selectAiPersona } from '@/api/aiAgent'
import { formatDateTime } from '@/utils/format'

const authStore = useAuthStore()

const loading = ref(false)
const saving = ref(false)
const pwdSaving = ref(false)
const avatarUploading = ref(false)
const pwdFormRef = ref(null)

const personas = ref([])
const activePersona = ref('')
const personaLoading = ref(false)
const personaSaving = ref(false)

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
    UiMessage.success('头像已上传，记得点保存')
  } catch (err) {
    UiMessage.error(err?.message || '头像上传失败')
  } finally {
    avatarUploading.value = false
  }
}

async function loadPersonas() {
  personaLoading.value = true
  try {
    const res = await getAiPersonas()
    personas.value = Array.isArray(res?.personas) ? res.personas : []
    activePersona.value = res?.activeCode || ''
  } catch {
    // 拦截器已统一提示
  } finally {
    personaLoading.value = false
  }
}

async function choosePersona(persona) {
  if (personaSaving.value || persona.code === activePersona.value) return
  personaSaving.value = true
  try {
    const res = await selectAiPersona(persona.code)
    personas.value = Array.isArray(res?.personas) ? res.personas : personas.value
    activePersona.value = res?.activeCode || persona.code
    UiMessage.success(`已切换为「${persona.name}」`)
  } catch {
    // 拦截器已统一提示
  } finally {
    personaSaving.value = false
  }
}

async function handleSaveProfile() {
  if (!form.nickname.trim()) {
    UiMessage.warning('昵称不能为空')
    return
  }
  saving.value = true
  try {
    await authStore.updateProfile({
      nickname: form.nickname.trim(),
      email: form.email.trim(),
      avatar: form.avatar || ''
    })
    UiMessage.success('资料已更新')
    fillForm()
  } catch (err) {
    UiMessage.error(err?.message || '保存失败')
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
    UiMessage.success('密码修改成功')
    pwdForm.oldPassword = ''
    pwdForm.newPassword = ''
    pwdForm.confirmPassword = ''
    pwdFormRef.value?.clearValidate()
  } catch (err) {
    UiMessage.error(err?.message || '修改失败')
  } finally {
    pwdSaving.value = false
  }
}

onMounted(async () => {
  loading.value = true
  try {
    await authStore.fetchMe()
  } catch {
    UiMessage.error('加载个人信息失败')
  } finally {
    fillForm()
    loading.value = false
    void loadPersonas()
  }
})
</script>

<style scoped lang="scss">
.profile-page {
  .panel {
    border-radius: 12px;
    margin-bottom: 14px;

    .panel-title {
      font-weight: 700;
    }
  }

  .avatar-row {
    display: flex;
    align-items: center;
    gap: 14px;
    margin-bottom: 16px;

    .avatar {
      background-color: var(--accent);
      color: #fbf8f1;
      font-size: 1.4rem;
      flex-shrink: 0;
    }

    .avatar-actions {
      display: flex;
      flex-direction: column;
      align-items: flex-start;
      gap: 6px;
    }

  }

  .meta-row {
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 8px 0;
    font-size: 0.875rem;
    border-bottom: 1px dashed var(--border-subtle);

    &:last-child {
      border-bottom: none;
    }

    span {
      color: var(--text-secondary);
    }
  }

  .persona-panel {
    margin-top: 4px;
  }

  .persona-grid {
    display: grid;
    grid-template-columns: repeat(3, minmax(0, 1fr));
    gap: 12px;
    min-height: 100px;
  }

  .persona-option {
    display: flex;
    flex-direction: column;
    align-items: stretch;
    justify-content: flex-start;
    gap: 5px;
    height: auto;
    padding: 14px;
    text-align: left;
    font: inherit;
    color: inherit;
    white-space: normal;
    background: var(--bg-elevated);
    border: 1px solid var(--border-subtle);
    border-radius: 10px;
    box-shadow: none;
    cursor: pointer;
    transition: border-color 0.18s ease, background-color 0.18s ease, box-shadow 0.18s ease;

    &:hover:not(:disabled) {
      border-color: var(--accent-medium);
      background: color-mix(in srgb, var(--surface) 38%, var(--bg-elevated));
    }

    &:disabled {
      cursor: wait;
      opacity: 0.7;
    }

    &.is-active {
      border-color: var(--accent);
      box-shadow: inset 0 2px 0 var(--accent);
      background: color-mix(in srgb, var(--accent-soft) 48%, var(--bg-elevated));
    }
  }

  .persona-option__head {
    display: flex;
    flex-wrap: wrap;
    align-items: center;
    gap: 8px;

    strong {
      color: var(--text-primary);
      font-size: 13.5px;
      font-weight: 600;
    }
  }

  .persona-option__desc {
    color: var(--text-secondary);
    font-size: 12px;
    line-height: 1.55;
  }
}

@media (max-width: 900px) {
  .profile-page .persona-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 600px) {
  .profile-page .avatar-row {
    flex-wrap: wrap;
  }

  .profile-page .persona-grid {
    grid-template-columns: 1fr;
  }
}
</style>
