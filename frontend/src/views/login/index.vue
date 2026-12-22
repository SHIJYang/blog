<template>
  <div class="login-page">
    <div class="login-top">
      <router-link to="/" class="login-brand">{{ siteName }}</router-link>
      <router-link to="/" class="login-back">
        <ArrowLeft :size="14" />
        返回首页
      </router-link>
    </div>

    <main class="login-main">
      <div class="login-card">
        <h1 class="login-title rise-in">{{ mode === 'login' ? '登录' : '注册' }}</h1>
        <div class="login-rule rise-in" style="animation-delay: 0.05s"></div>

        <!-- 登录 -->
        <form
          v-if="mode === 'login'"
          class="login-form rise-in"
          style="animation-delay: 0.1s"
          novalidate
          @submit.prevent="handleLogin"
        >
          <div class="field">
            <label for="login-username">用户名</label>
            <input
              id="login-username"
              v-model.trim="loginForm.username"
              type="text"
              name="username"
              autocomplete="username"
              maxlength="20"
              :aria-invalid="!!errors.username"
              :aria-describedby="errors.username ? 'login-username-error' : undefined"
              @blur="validateLoginField('username')"
            />
            <p v-if="errors.username" id="login-username-error" class="field-error">{{ errors.username }}</p>
          </div>

          <div class="field">
            <label for="login-password">密码</label>
            <input
              id="login-password"
              v-model="loginForm.password"
              type="password"
              name="password"
              autocomplete="current-password"
              maxlength="20"
              :aria-invalid="!!errors.password"
              :aria-describedby="errors.password ? 'login-password-error' : undefined"
              @blur="validateLoginField('password')"
            />
            <p v-if="errors.password" id="login-password-error" class="field-error">{{ errors.password }}</p>
          </div>

          <p v-if="formError" class="form-error" role="alert">{{ formError }}</p>

          <button type="submit" class="submit-btn" :disabled="loginLoading">
            {{ loginLoading ? '正在登录…' : '登录' }}
          </button>
        </form>

        <!-- 注册 -->
        <form
          v-else
          class="login-form rise-in"
          style="animation-delay: 0.1s"
          novalidate
          @submit.prevent="handleRegister"
        >
          <div class="field">
            <label for="reg-username">用户名</label>
            <input
              id="reg-username"
              v-model.trim="registerForm.username"
              type="text"
              name="username"
              autocomplete="username"
              maxlength="20"
              :aria-invalid="!!errors.username"
              @blur="validateRegisterField('username')"
            />
            <p v-if="errors.username" class="field-error">{{ errors.username }}</p>
          </div>

          <div class="field">
            <label for="reg-nickname">昵称</label>
            <input
              id="reg-nickname"
              v-model.trim="registerForm.nickname"
              type="text"
              name="nickname"
              autocomplete="nickname"
              :aria-invalid="!!errors.nickname"
              @blur="validateRegisterField('nickname')"
            />
            <p v-if="errors.nickname" class="field-error">{{ errors.nickname }}</p>
          </div>

          <div class="field">
            <label for="reg-email">邮箱</label>
            <input
              id="reg-email"
              v-model.trim="registerForm.email"
              type="email"
              name="email"
              autocomplete="email"
              :aria-invalid="!!errors.email"
              @blur="validateRegisterField('email')"
            />
            <p v-if="errors.email" class="field-error">{{ errors.email }}</p>
          </div>

          <div class="field">
            <label for="reg-password">密码</label>
            <input
              id="reg-password"
              v-model="registerForm.password"
              type="password"
              name="password"
              autocomplete="new-password"
              maxlength="20"
              placeholder="8–20 位，需同时包含字母和数字"
              :aria-invalid="!!errors.password"
              @blur="validateRegisterField('password')"
            />
            <p v-if="errors.password" class="field-error">{{ errors.password }}</p>
          </div>

          <p v-if="formError" class="form-error" role="alert">{{ formError }}</p>

          <button type="submit" class="submit-btn" :disabled="registerLoading">
            {{ registerLoading ? '正在注册…' : '注册' }}
          </button>
        </form>

        <div class="login-foot rise-in" style="animation-delay: 0.16s">
          <span>{{ mode === 'login' ? '还没有账号？' : '已有账号？' }}</span>
          <button type="button" class="switch-link" @click="switchMode">
            {{ mode === 'login' ? '注册一个' : '直接登录' }}
          </button>
        </div>
      </div>
    </main>
  </div>
</template>

<script setup>
import { computed, reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { ArrowLeft } from 'lucide-vue-next'
import { useAuthStore } from '@/stores/auth'
import { useConfigStore } from '@/stores/config'
import { register as registerApi } from '@/api/auth'
import { toast } from '@/utils/toast'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()
const configStore = useConfigStore()

const siteName = computed(() => configStore.configData?.blogname || '蒜泡水')

const mode = ref('login')
const formError = ref('')

// ── 登录 ──
const loginLoading = ref(false)
const loginForm = reactive({ username: '', password: '' })
const errors = reactive({ username: '', password: '', nickname: '', email: '' })

function validateLoginField(field) {
  if (field === 'username') {
    const v = loginForm.username
    errors.username = !v ? '请输入用户名' : v.length < 2 || v.length > 20 ? '用户名需为 2–20 个字符' : ''
  }
  if (field === 'password') {
    const v = loginForm.password
    errors.password = !v ? '请输入密码' : v.length < 6 || v.length > 20 ? '密码需为 6–20 个字符' : ''
  }
  return !errors[field]
}

async function handleLogin() {
  formError.value = ''
  const results = ['username', 'password'].map(validateLoginField)
  if (results.includes(false) || loginLoading.value) return

  loginLoading.value = true
  try {
    const response = await authStore.login({ username: loginForm.username, password: loginForm.password })
    if (!response?.token) throw new Error('登录失败，请检查用户名和密码')
    const { token, role } = response
    // 存储与状态统一交给 store，避免各处漏写 tokenAt
    authStore.setAuth(token, role, loginForm.username)
    // 拉一次资料填顶栏昵称/头像；失败不阻塞登录流程
    authStore.fetchMe().catch(() => {})

    const redirect = safeRedirect(route.query.redirect)
    const isAdmin = role === 'ADMIN' || role === 'AUTHOR'
    router.replace(redirect || (isAdmin ? '/admin' : '/'))
    toast(isAdmin ? (role === 'ADMIN' ? '管理员登录成功' : '作者登录成功') : '登录成功', 'success')
  } catch (err) {
    formError.value = err?.message || '登录失败，请重试'
  } finally {
    loginLoading.value = false
  }
}

function safeRedirect(value) {
  if (typeof value !== 'string') return ''
  return value.startsWith('/') && !value.startsWith('//') ? value : ''
}

// ── 注册 ──
const registerLoading = ref(false)
const registerForm = reactive({ username: '', password: '', nickname: '', email: '' })
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/

function validateRegisterField(field) {
  const f = registerForm
  if (field === 'username') {
    errors.username = !f.username
      ? '请输入用户名'
      : f.username.length < 4 || f.username.length > 20
        ? '用户名需为 4–20 个字符'
        : ''
  }
  if (field === 'nickname') {
    errors.nickname = !f.nickname ? '请输入昵称' : ''
  }
  if (field === 'email') {
    errors.email = !f.email ? '请输入邮箱' : !EMAIL_RE.test(f.email) ? '请输入有效的邮箱地址' : ''
  }
  if (field === 'password') {
    errors.password = !f.password
      ? '请输入密码'
      : f.password.length < 8 || f.password.length > 20
        ? '密码需为 8–20 位'
        : !/^(?=.*[A-Za-z])(?=.*\d).+$/.test(f.password)
          ? '密码需同时包含字母和数字'
          : ''
  }
  return !errors[field]
}

async function handleRegister() {
  formError.value = ''
  const results = ['username', 'nickname', 'email', 'password'].map(validateRegisterField)
  if (results.includes(false) || registerLoading.value) return

  registerLoading.value = true
  try {
    await registerApi({ ...registerForm })
    toast('注册成功，请登录', 'success')
    loginForm.username = registerForm.username
    loginForm.password = ''
    switchMode('login')
  } catch (err) {
    formError.value = err?.message || '注册失败，请重试'
  } finally {
    registerLoading.value = false
  }
}

function switchMode(next) {
  mode.value = next || (mode.value === 'login' ? 'register' : 'login')
  formError.value = ''
  Object.keys(errors).forEach((k) => (errors[k] = ''))
}
</script>

<style scoped lang="scss">
.login-page {
  min-height: 100vh;
  display: flex;
  flex-direction: column;
  background-color: var(--bg);
  background-image: radial-gradient(900px 420px at 50% -120px, rgba(184, 134, 11, 0.09), transparent 70%);
}

.login-top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: 24px 32px;
}

.login-brand {
  font-family: var(--font-display);
  font-size: 1.5rem;
  font-weight: 600;
  letter-spacing: -0.02em;
  color: var(--text-primary);
}

.login-back {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 500;
  color: var(--text-secondary);
  transition: color 0.2s;
}

.login-back:hover {
  color: var(--accent-strong);
}

.login-main {
  flex: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 24px 24px 80px;
}

.login-card {
  width: 100%;
  max-width: 400px;
  display: flex;
  flex-direction: column;
  align-items: center;
}

.login-title {
  margin: 0;
  font-family: var(--font-display);
  font-size: 3.4rem;
  font-weight: 500;
  letter-spacing: -0.035em;
  line-height: 1;
  color: var(--text-primary);
}

.login-rule {
  width: 40px;
  height: 1px;
  background: var(--ink);
  margin: 30px 0 34px;
}

.login-form {
  width: 100%;
}

.field {
  margin-bottom: 26px;
}

.field label {
  display: block;
  margin-bottom: 6px;
  font-family: var(--font-ui);
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.08em;
  color: var(--text-primary);
}

.field input {
  width: 100%;
  padding: 8px 0;
  font-family: var(--font-ui);
  font-size: 1.05rem;
  color: var(--text-primary);
  background: transparent;
  border: none;
  border-bottom: 1px solid var(--text-primary);
  border-radius: 0;
  outline: none;
  transition: border-color 0.25s, box-shadow 0.25s;
}

.field input::placeholder {
  color: var(--text-muted);
  font-size: 0.88rem;
}

.field input:focus {
  border-bottom-color: var(--accent);
  box-shadow: 0 1px 0 0 var(--accent);
}

.field input[aria-invalid='true'] {
  border-bottom-color: var(--danger);
}

.field-error {
  margin: 6px 0 0;
  font-family: var(--font-ui);
  font-size: 12px;
  color: var(--danger);
}

.form-error {
  margin: 0 0 16px;
  padding: 10px 14px;
  font-family: var(--font-ui);
  font-size: 13px;
  color: var(--danger);
  background: rgba(180, 69, 47, 0.08);
  border: 1px solid rgba(180, 69, 47, 0.25);
  border-radius: 2px;
  text-align: center;
}

.submit-btn {
  width: 100%;
  margin-top: 6px;
  padding: 15px 0;
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 600;
  letter-spacing: 0.1em;
  color: #fbf8f1;
  background: var(--ink);
  border: none;
  border-radius: 2px;
  cursor: pointer;
  transition: background 0.25s, letter-spacing 0.25s;
}

.submit-btn:hover:not(:disabled) {
  background: var(--ink-hover);
  letter-spacing: 0.16em;
}

.submit-btn:disabled {
  opacity: 0.5;
  cursor: not-allowed;
}

.login-foot {
  display: flex;
  align-items: center;
  gap: 6px;
  margin-top: 34px;
  font-family: var(--font-ui);
  font-size: 13px;
  color: var(--text-muted);
}

.switch-link {
  padding: 8px 4px;
  margin: -8px 0;
  background: none;
  border: none;
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 600;
  color: var(--text-primary);
  cursor: pointer;
  transition: color 0.2s;
}

.switch-link:hover {
  color: var(--accent-strong);
}

@media (max-width: 480px) {
  .login-top {
    padding: 18px 20px;
  }

  .login-title {
    font-size: 2.6rem;
  }

  .login-main {
    padding-bottom: 56px;
  }
}
</style>
