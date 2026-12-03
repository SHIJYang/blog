import request from '@/utils/request'

export function login(data) {
  return request({
    url: '/auth/login',
    method: 'post',
    data
  })
}

export function register(data) {
  return request({
    url: '/auth/register',
    method: 'post',
    data
  })
}

/** 当前登录用户资料（登录后拉一次，用于顶栏与个人中心） */
export function getMe() {
  return request({
    url: '/auth/me',
    method: 'get'
  })
}

/** 修改自己的昵称 / 邮箱 / 头像 */
export function updateProfile(data) {
  return request({
    url: '/auth/profile',
    method: 'put',
    data
  })
}

/** 自助修改密码（需原密码） */
export function changePassword(data) {
  return request({
    url: '/auth/password',
    method: 'put',
    data
  })
}

/** 静默续期：用仍在有效期内的 token 换新票 */
export function refreshToken() {
  return request({
    url: '/auth/refresh',
    method: 'post'
  })
}
