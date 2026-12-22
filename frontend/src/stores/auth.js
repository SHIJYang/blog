// stores/auth.js
import { defineStore } from 'pinia'
import {
  login as loginApi,
  register as registerApi,
  getMe,
  updateProfile as updateProfileApi,
  changePassword as changePasswordApi,
  refreshToken as refreshTokenApi
} from '@/api/auth'

/** token 距今超过这个天数就静默续期，避免活用户在第 8 天被踢下线 */
const REFRESH_AFTER_DAYS = 3

const readNumber = (key) => {
  const raw = localStorage.getItem(key)
  const n = Number(raw)
  return Number.isFinite(n) && n > 0 ? n : 0
}

export const useAuthStore = defineStore('auth', {
  state: () => ({
    token: localStorage.getItem('token') || '',
    role: localStorage.getItem('role') || '',
    username: localStorage.getItem('username') || '',
    // 登录后由 fetchMe() 填充：昵称、头像、邮箱等
    userInfo: null,
    // 上次拿票时间（毫秒），用于判断是否需要静默续期
    tokenAt: readNumber('tokenAt')
  }),

  getters: {
    isLoggedIn: (state) => !!state.token,
    isAdmin: (state) => state.role === 'ADMIN',
    // AUTHOR 也能进后台（只能管自己的文章/分类/标签）
    canUseAdmin: (state) => state.role === 'ADMIN' || state.role === 'AUTHOR',
    displayName: (state) => state.userInfo?.nickname || state.username || '',
    avatar: (state) => state.userInfo?.avatar || ''
  },

  actions: {
    // 登录
    async login(loginForm) {
      return await loginApi(loginForm)
    },

    // 注册
    async register(regForm) {
      return await registerApi(regForm)
    },

    /**
     * 设置认证信息。
     * 统一在这里写 localStorage，避免各页面各写一遍导致漏字段。
     */
    setAuth(token, role, username) {
      this.token = token
      this.role = role
      this.username = username || this.username
      this.tokenAt = Date.now()
      localStorage.setItem('token', this.token)
      localStorage.setItem('role', this.role)
      localStorage.setItem('username', this.username)
      localStorage.setItem('tokenAt', String(this.tokenAt))
    },

    /** 拉取当前用户资料（顶栏头像/昵称、个人中心回填都用它） */
    async fetchMe() {
      const info = await getMe()
      this.userInfo = info
      if (info?.role && info.role !== this.role) {
        // 管理员在后台改过角色，这里同步一次，避免前端守卫用旧角色
        this.role = info.role
        localStorage.setItem('role', info.role)
      }
      if (info?.nickname) {
        this.username = this.username || info.username
      }
      return info
    },

    async updateProfile(payload) {
      const info = await updateProfileApi(payload)
      this.userInfo = info
      return info
    },

    async changePassword(payload) {
      return await changePasswordApi(payload)
    },

    /**
     * 静默续期：启动时调用，距上次取票超过 3 天才真的请求。
     * 失败（token 过期/被禁用）直接静默忽略，由后续请求的 401 兜底。
     */
    async refreshIfNeeded() {
      if (!this.token) return false
      const ageMs = Date.now() - this.tokenAt
      if (this.tokenAt && ageMs < REFRESH_AFTER_DAYS * 24 * 60 * 60 * 1000) return false
      try {
        const res = await refreshTokenApi()
        if (res?.token) {
          this.setAuth(res.token, res.role || this.role, this.username)
          return true
        }
      } catch (e) {
        // 凭证已失效（401）：清空本地登录态，停留在当前公开页面
        if (e?.code === 401 || e?.response?.status === 401) {
          this.logout()
        }
      }
      return false
    },

    // 清除认证信息
    logout() {
      this.token = ''
      this.role = ''
      this.username = ''
      this.tokenAt = 0
      this.userInfo = null
      localStorage.removeItem('token')
      localStorage.removeItem('role')
      localStorage.removeItem('username')
      localStorage.removeItem('tokenAt')
    }
  }
})
