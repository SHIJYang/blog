import request from '@/utils/request'

/**
 * Agnes 图片 / 视频生成工具（经后端代理）
 * API Key 只保存在服务端 AI 中心，前端不接触、不落浏览器存储。
 */
export function createAgnesImage(data) {
  return request({
    url: '/ai/agnes/images',
    method: 'post',
    data,
    timeout: 100000
  })
}

export function getAgnesImage(id) {
  return request({
    url: `/ai/agnes/images/${encodeURIComponent(id)}`,
    method: 'get',
    timeout: 35000
  })
}

export function createAgnesVideo(data) {
  return request({
    url: '/ai/agnes/videos',
    method: 'post',
    data,
    timeout: 90000
  })
}

export function getAgnesVideo(id, modelName) {
  return request({
    url: `/ai/agnes/videos/${encodeURIComponent(id)}`,
    method: 'get',
    params: modelName ? { model_name: modelName } : undefined,
    timeout: 35000
  })
}

/**
 * 后端代取 Agnes 生成的图片/视频资源，返回 Blob。
 * 后端错误按 Result 契约返回 HTTP 200 + JSON，这里识别成异常抛出。
 */
export async function fetchAgnesMedia(url) {
  const response = await request({
    url: '/ai/agnes/media',
    method: 'get',
    params: { url },
    responseType: 'blob',
    timeout: 125000
  })
  const blob = response.data
  if (blob && blob.type && blob.type.includes('application/json')) {
    const text = await blob.text()
    let payload = null
    try {
      payload = JSON.parse(text)
    } catch {
      payload = null
    }
    throw new Error(payload?.message || '媒体加载失败')
  }
  return blob
}
