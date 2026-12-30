import request from '@/utils/request'

/** AI Agent 能力配置：Skill / 工具开关 + 全局 AI 性格（管理员） */
export function getAiAgentConfig() {
  return request({
    url: '/admin/ai-agent',
    method: 'get'
  })
}

export function saveAiAgentConfig(data) {
  return request({
    url: '/admin/ai-agent',
    method: 'put',
    data
  })
}

/** Skill Prompt 版本发布复用既有 ai_prompt 接口 */
export function createAiPrompt(data) {
  return request({
    url: '/admin/ai-prompts',
    method: 'post',
    data
  })
}

/** 当前用户可选 AI 人设列表 / 选择人设 */
export function getAiPersonas() {
  return request({
    url: '/ai/persona',
    method: 'get'
  })
}

export function selectAiPersona(code) {
  return request({
    url: '/ai/persona',
    method: 'put',
    data: { code }
  })
}
