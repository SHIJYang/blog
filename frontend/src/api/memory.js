import request from '@/utils/request'

/**
 * Memory 记忆管理接口
 * 后端唯一实现为 next-web（/api/memory/**）；管理端通过 scope=all 显式声明跨用户查看。
 */

/** 统计概览 */
export function getMemoryStat(userId) {
  return request({
    url: '/memory/stat',
    method: 'get',
    params: { scope: 'all', ...(userId ? { userId } : {}) }
  })
}

/**
 * 记忆列表（分页）
 * @param {object} query MemoryQueryDto: { current?, size?, status?, order? }
 * @param {number} [userId] 管理员可选：指定用户；不传=全部
 * @param {boolean} [scopeAll] 仅管理端跨用户查看时传 true；前台拾光页只读本人数据
 */
export function getMemoryList(query, userId, scopeAll = false) {
  return request({
    url: '/memory/list',
    method: 'get',
    // 后端按平铺参数绑定（current / size / status / order）；scope=all 仅管理员生效
    params: { ...query, ...(scopeAll ? { scope: 'all' } : {}), ...(userId ? { userId } : {}) }
  })
}

/**
 * 记忆搜索（分页）
 * @param {object} dto MemorySearchDto: { keyword?, current?, size? }
 * @param {number} [userId] 管理员可选
 * @param {boolean} [scopeAll] 仅管理端跨用户搜索时传 true
 */
export function searchMemory(dto, userId, scopeAll = false) {
  return request({
    url: '/memory/search',
    method: 'get',
    params: { ...dto, ...(scopeAll ? { scope: 'all' } : {}), ...(userId ? { userId } : {}) }
  })
}

/** 记忆详情（scopeAll 仅管理端传 true） */
export function getMemoryDetail(memoryId, scopeAll = false) {
  return request({
    url: '/memory/detail',
    method: 'get',
    params: { memoryId, ...(scopeAll ? { scope: 'all' } : {}) }
  })
}

/** AI 开场白 */
export function getMemoryOpening(memoryId) {
  return request({
    url: '/memory/ai/opening',
    method: 'get',
    params: { memoryId }
  })
}

/** 发布状态 */
export function getMemoryPublishStatus(memoryId) {
  return request({
    url: '/memory/publish-status',
    method: 'get',
    params: { memoryId }
  })
}

/**
 * 创建记忆（上传文件）
 * @param {File} file 记忆源文件
 */
export function createMemory(file) {
  const formData = new FormData()
  formData.append('file', file)
  return request({
    url: '/memory/create',
    method: 'post',
    data: formData
  })
}

/**
 * 日记转为博客公开文章（幂等：已发布则返回已有文章ID）
 * @param {number} memoryId 记忆 ID
 * @returns {Promise<number>} 文章 ID
 */
export function publishMemory(memoryId) {
  return request({
    url: '/memory/publish',
    method: 'post',
    data: { memoryId }
  })
}

/**
 * 废弃记忆（状态置为已废弃 + 清理向量）
 * @param {number} memoryId 记忆 ID
 */
export function abandonMemory(memoryId) {
  return request({
    url: '/memory/abandon',
    method: 'post',
    data: { memoryId }
  })
}

/**
 * 浓缩/自定义标题
 * @param {number} memoryId
 * @param {string} [customTitle]
 */
export function condenseMemory(memoryId, customTitle) {
  return request({
    url: '/memory/condense',
    method: 'post',
    data: { memoryId, customTitle }
  })
}

/**
 * 文字对话
 * @param {object} payload ChatSendDto: { memoryId, content }
 */
export function chatSendMemory(payload) {
  return request({
    url: '/memory/chat/send',
    method: 'post',
    data: payload
  })
}

/**
 * 文字对话（SSE 流式）
 * 后端返回 event: delta / tool / done / error；非 SSE 响应时兼容回退 JSON。
 * @param {{ memoryId: number, content: string }} payload
 * @param {{ onDelta?: (text: string) => void, onTool?: (trace: { name: string, ok: boolean }) => void, signal?: AbortSignal }} handlers
 */
export async function chatSendMemoryStream(payload, handlers = {}) {
  const token = localStorage.getItem('token') || ''
  const res = await fetch('/api/memory/chat/send', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(token ? { Authorization: `Bearer ${token}` } : {})
    },
    body: JSON.stringify({ ...payload, stream: true }),
    signal: handlers.signal
  })
  if (!res.ok) throw new Error(`请求失败（HTTP ${res.status}）`)
  const contentType = res.headers.get('content-type') || ''
  if (!contentType.includes('text/event-stream')) {
    const json = await res.json().catch(() => null)
    if (json?.code === 200) {
      const data = json.data || {}
      if (data.reply) handlers.onDelta?.(data.reply)
      return data
    }
    const err = new Error(json?.message || '发送失败')
    err.code = json?.code
    throw err
  }
  const reader = res.body?.getReader()
  if (!reader) throw new Error('当前浏览器不支持流式响应')
  const decoder = new TextDecoder()
  let buffer = ''
  let eventName = 'message'
  let dataLines = []
  let finalResult = null
  let streamError = null

  const dispatch = () => {
    if (!dataLines.length) {
      eventName = 'message'
      return
    }
    const raw = dataLines.join('\n')
    dataLines = []
    const currentEvent = eventName
    eventName = 'message'
    if (!raw) return
    let data
    try {
      data = JSON.parse(raw)
    } catch {
      data = raw
    }
    if (currentEvent === 'delta' && data?.text) {
      handlers.onDelta?.(String(data.text))
    } else if (currentEvent === 'tool' && data && typeof data === 'object') {
      handlers.onTool?.(data)
    } else if (currentEvent === 'done' && data && typeof data === 'object') {
      finalResult = data
    } else if (currentEvent === 'error') {
      const err = new Error(data?.message || 'AI 服务暂时不可用')
      err.code = data?.code
      streamError = err
    }
  }
  const processLine = (rawLine) => {
    const line = rawLine.endsWith('\r') ? rawLine.slice(0, -1) : rawLine
    if (line === '') {
      dispatch()
      return
    }
    if (line.startsWith(':')) return
    if (line.startsWith('event:')) {
      eventName = line.slice(6).trim() || 'message'
      return
    }
    if (line.startsWith('data:')) {
      dataLines.push(line.slice(5).replace(/^ /, ''))
    }
  }

  try {
    while (true) {
      const { value, done } = await reader.read()
      if (done) break
      buffer += decoder.decode(value, { stream: true })
      let newlineIndex = buffer.indexOf('\n')
      while (newlineIndex >= 0) {
        processLine(buffer.slice(0, newlineIndex))
        buffer = buffer.slice(newlineIndex + 1)
        newlineIndex = buffer.indexOf('\n')
      }
    }
    buffer += decoder.decode()
    if (buffer) {
      for (const line of buffer.split('\n')) processLine(line)
    }
    dispatch()
  } finally {
    try {
      reader.releaseLock()
    } catch {
      // ignore
    }
  }
  if (streamError) throw streamError
  if (!finalResult) throw new Error('AI 回复中断，请重试')
  return finalResult
}

/**
 * 图片对话
 * @param {number} memoryId
 * @param {File} file 图片文件
 */
export function chatImgMemory(memoryId, file) {
  const formData = new FormData()
  formData.append('file', file)
  return request({
    url: '/memory/chat/img',
    method: 'post',
    data: formData,
    params: { memoryId }
  })
}

/**
 * 查询某条记忆的一句话知识点
 * @param {number} memoryId
 * @returns {Promise<Array<{id,content,emotion}>>}
 */
export function getMemoryInsights(memoryId) {
  return request({
    url: '/memory/insights',
    method: 'get',
    params: { memoryId }
  })
}

/**
 * 用户手动添加一条记忆闪光点（自动向量化，后续聊天可提起）
 * @param {number} memoryId
 * @param {string} content
 */
export function addMemoryInsight(memoryId, content) {
  return request({
    url: '/memory/insight/add',
    method: 'post',
    data: { memoryId, content }
  })
}

/**
 * 删除一条记忆闪光点（仅本人/管理员）
 * @param {number} insightId
 */
export function deleteMemoryInsight(insightId) {
  return request({
    url: '/memory/insight/delete',
    method: 'post',
    data: { insightId }
  })
}

/**
 * 设置记忆隐私等级（0-公开 1-私密 2-封存）
 * @param {number} memoryId
 * @param {number} privacy 0/1/2
 */
export function setMemoryPrivacy(memoryId, privacy) {
  return request({
    url: '/memory/privacy',
    method: 'post',
    data: { memoryId, privacy }
  })
}

/**
 * 编辑记忆（标题 / 情绪标签多选 / 正文）
 * @param {object} params { memoryId, autoTitle?, emotions?:string[], finalDiary? }
 */
export function updateMemory(params) {
  return request({
    url: '/memory/update',
    method: 'post',
    data: params
  })
}

/**
 * 当前用户情绪标签统计
 * @param {number} [userId] 管理员可选
 * @param {boolean} [scopeAll] 仅管理端跨用户统计时传 true
 * @returns {Promise<Array<{emotion:string,count:number}>>}
 */
export function getMemoryEmotionStats(userId, scopeAll = false) {
  return request({
    url: '/memory/emotion/stats',
    method: 'get',
    params: { ...(scopeAll ? { scope: 'all' } : {}), ...(userId ? { userId } : {}) }
  })
}

/**
 * 触发情绪归并（仅作用于当前登录账号自己的记忆）
 */
export function mergeMemoryEmotions() {
  return request({
    url: '/memory/emotion/merge',
    method: 'post'
  })
}

// ==================== 封存 PIN（D2/D11） ====================

/** PIN 状态：{ hasPin, locked, lockedUntil, unlocked } */
export function getMemoryPinStatus() {
  return request({
    url: '/memory/pin/status',
    method: 'get'
  })
}

/** 设置 / 重置封存 PIN（4~6 位数字） */
export function setMemoryPin(pin) {
  return request({
    url: '/memory/pin/set',
    method: 'post',
    data: { pin }
  })
}

/** 校验 PIN，成功返回 { token, expiresIn }（5 分钟无操作失效） */
export function verifyMemoryPin(pin) {
  return request({
    url: '/memory/pin/verify',
    method: 'post',
    data: { pin }
  })
}

// ==================== 纯文本碎念 / 时光轴 ====================

/**
 * 写一条纯文本碎念
 * @param {object} payload { content, title?, emotions?:string[], privacy?:0|1 }
 */
export function createMemoryFragment(payload) {
  return request({
    url: '/memory/fragment',
    method: 'post',
    data: payload
  })
}

/** 时光轴：按月聚合 */
export function getMemoryTimeline(params) {
  return request({
    url: '/memory/timeline',
    method: 'get',
    params
  })
}

/** 那年今日 */
export function getMemoryOnThisDay(date) {
  return request({
    url: '/memory/on-this-day',
    method: 'get',
    params: date ? { date } : {}
  })
}

// ==================== 公开记忆（D14，未登录可读） ====================

export function getPublicMemories(params) {
  return request({
    url: '/public/memories/page',
    method: 'get',
    params
  })
}

export function getPublicMemoryDetail(id) {
  return request({
    url: `/public/memories/${id}`,
    method: 'get'
  })
}
