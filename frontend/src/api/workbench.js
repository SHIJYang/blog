import request from '@/utils/request'

/** 公开：工作台项目列表（含分类、已选资产与源码包信息） */
export function getPublicWorkbench() {
  return request({
    url: '/public/workbench',
    method: 'get'
  })
}

/** 后台：工作台项目分页列表 + 统计 */
export function getWorkbenchPage(params) {
  return request({
    url: '/admin/workbench',
    method: 'get',
    params
  })
}

export function createWorkbenchProject(data) {
  return request({
    url: '/admin/workbench',
    method: 'post',
    data,
    timeout: 20000
  })
}

export function updateWorkbenchProject(data) {
  return request({
    url: '/admin/workbench',
    method: 'put',
    data,
    timeout: 20000
  })
}

export function deleteWorkbenchProject(id) {
  return request({
    url: `/admin/workbench/${id}`,
    method: 'delete'
  })
}

/** 立即拉取最新 Release 与仓库元数据并写回 */
export function syncWorkbenchProject(id) {
  return request({
    url: `/admin/workbench/${id}/sync`,
    method: 'post',
    timeout: 25000
  })
}

/** 预览 GitHub 仓库信息 / 最新 Release / 分支列表（不落库） */
export function previewGithubRepo(repo) {
  return request({
    url: '/admin/workbench/github',
    method: 'get',
    params: { repo },
    timeout: 25000
  })
}

export function getWorkbenchSettings() {
  return request({
    url: '/admin/workbench/settings',
    method: 'get'
  })
}

export function updateWorkbenchSettings(data) {
  return request({
    url: '/admin/workbench/settings',
    method: 'put',
    data
  })
}

/** 下载代理地址：同源相对路径，dev 走 Vite 代理，生产走 Nginx 反代 */
export function workbenchDownloadUrl(projectId, assetKey) {
  return `/api/public/workbench/download?projectId=${encodeURIComponent(projectId)}&asset=${encodeURIComponent(assetKey)}`
}
