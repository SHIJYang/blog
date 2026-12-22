import axios from 'axios'
import router from '@/router'
import { toastError } from '@/utils/toast'

const request = axios.create({
  // 固定使用相对路径：dev 由 vite proxy 转发到本机 8080，生产由 Nginx 同域反代
  baseURL: '/api',
  timeout: 10000
})

// 请求拦截器
request.interceptors.request.use(
  (config) => {
    const token = localStorage.getItem('token')
    if (token) {
      // 按照后端 JwtAuthenticationTokenFilter 的要求配置请求头
      config.headers['Authorization'] = `Bearer ${token}`
    }
    // 封存解锁令牌：5 分钟无操作失效，由后端滑动续期
    const sealedToken = localStorage.getItem('sealedToken')
    if (sealedToken) {
      config.headers['X-Sealed-Token'] = sealedToken
    }
    return config
  },
  (error) => {
    return Promise.reject(error)
  }
)

// 响应拦截器
request.interceptors.response.use(
  (response) => {
    const res = response.data

    // 如果是二进制等非 JSON 响应，直接返回
    if (response.config.responseType === 'blob') {
      return response
    }

    // 根据后端定义的 Result 类，200 表示操作成功
    if (res.code === 200) {
      return res.data
    } else {
      // 403 是业务拒绝（如封存未解锁、无权访问），不能把用户踢下线；
      // 401 视为登录失效：清掉本地凭证，但只在后台页面才跳登录页，
      // 公开页面（首页/文章等）保持停留，避免过期 token 把访客甩到登录页。
      if (res.code === 401) {
        clearAuthStorage()
        if (router.currentRoute.value.path.startsWith('/admin')) {
          router.push({
            path: '/login',
            query: { redirect: router.currentRoute.value.fullPath }
          })
        }
      }
      toastError(res.message || '操作失败')
      const err = new Error(res.message || 'Error')
      err.code = res.code
      return Promise.reject(err)
    }
  },
  (error) => {
    // 捕获网络异常等系统级错误
    if (error.response?.status === 401) {
      clearAuthStorage()
      if (router.currentRoute.value.path.startsWith('/admin')) {
        router.push({
          path: '/login',
          query: { redirect: router.currentRoute.value.fullPath }
        })
      }
    }
    toastError(error.message || '系统网络异常')
    return Promise.reject(error)
  }
)

function clearAuthStorage() {
  ;['token', 'role', 'username', 'tokenAt', 'sealedToken'].forEach((k) => localStorage.removeItem(k))
}

export default request