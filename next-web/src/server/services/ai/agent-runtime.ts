import { AppError } from '../../http/result'
import { getAgentTools, type AgentTool, type AgentToolContext } from './agent-tools'
import { resolveActiveProvider } from './provider'
import { getAgentSettings } from './settings'
import { getAgentSkill } from './skills'

/**
 * 轻量 Agent 运行时：在现有 chat() 之上支持只读工具调用（最多 2~3 轮）。
 * 不引入新框架/队列；无工具或模型不调用工具时行为与单次 chat 一致。
 */

export type AgentInputMessage = {
  role: 'user' | 'assistant'
  content: string
}

export interface RunAgentSkillInput {
  skillCode: string
  systemPrompt: string
  messages: AgentInputMessage[]
  ctx: AgentToolContext
  maxTokens?: number
  temperature?: number
}

export interface AgentToolCallTrace {
  name: string
  ok: boolean
}

export interface AgentRunResult {
  content: string
  toolsUsed: string[]
  toolCalls: AgentToolCallTrace[]
}

export interface AgentRunHooks {
  /** 提供时启用上游 SSE 流式输出，按增量回调文本 */
  onDelta?: (delta: string) => void
  /** 每轮工具调用结束后回调（含失败），用于前端实时展示检索状态 */
  onTool?: (trace: AgentToolCallTrace) => void
}

type ProviderMessage =
  | { role: 'system' | 'user'; content: string }
  | {
      role: 'assistant'
      content: string | null
      tool_calls?: ProviderToolCall[]
    }
  | { role: 'tool'; tool_call_id: string; name?: string; content: string }

type ProviderToolCall = {
  id?: string
  type?: string
  function?: {
    name?: string
    arguments?: string
  }
}

type ProviderAssistantMessage = {
  content?: string | null
  tool_calls?: ProviderToolCall[]
}

const DEFAULT_TIMEOUT_MS = 90_000
const MAX_TOOL_CALLS_PER_ROUND = 3
const MAX_TOOL_RESULT_CHARS = 3000

type AgentProvider = Awaited<ReturnType<typeof resolveActiveProvider>>

type StreamDelta = {
  content?: unknown
  tool_calls?: unknown
}

type RawStreamToolCall = {
  index?: unknown
  id?: unknown
  type?: unknown
  function?: { name?: unknown; arguments?: unknown }
}

/**
 * 解析 OpenAI 兼容上游 SSE：拼接 content 与分段 tool_calls 增量。
 * 文本增量实时回调 onDelta；工具参数跨多个 chunk 累积到完整 JSON 字符串。
 */
async function readProviderStream(
  response: Response,
  onDelta: (delta: string) => void,
): Promise<ProviderAssistantMessage> {
  const reader = response.body?.getReader()
  if (!reader) throw new AppError(500, 'AI 返回内容为空，请稍后再试')

  const decoder = new TextDecoder()
  let buffer = ''
  let content = ''
  let dataLines: string[] = []
  let streamError: string | null = null
  const toolCallMap = new Map<number, ProviderToolCall>()

  const handleEvent = () => {
    if (dataLines.length === 0) return
    const raw = dataLines.join('\n').trim()
    dataLines = []
    if (!raw || raw === '[DONE]') return

    let payload: Record<string, unknown>
    try {
      payload = JSON.parse(raw) as Record<string, unknown>
    } catch {
      return
    }
    if (payload.error && typeof payload.error === 'object') {
      const message = (payload.error as { message?: unknown }).message
      streamError = typeof message === 'string' && message.trim() ? message : 'AI 服务返回异常'
    }
    const choices = Array.isArray(payload.choices) ? payload.choices : []
    const choice = choices[0] as { delta?: StreamDelta; message?: StreamDelta } | undefined
    const delta = choice?.delta ?? choice?.message
    if (!delta || typeof delta !== 'object') return

    if (typeof delta.content === 'string' && delta.content.length > 0) {
      content += delta.content
      onDelta(delta.content)
    }

    const rawCalls = Array.isArray(delta.tool_calls) ? delta.tool_calls : []
    rawCalls.forEach((rawCall, i) => {
      if (!rawCall || typeof rawCall !== 'object') return
      const call = rawCall as RawStreamToolCall
      const index = typeof call.index === 'number' && Number.isFinite(call.index) ? call.index : i
      let acc = toolCallMap.get(index)
      if (!acc) {
        acc = { function: { name: '', arguments: '' } }
        toolCallMap.set(index, acc)
      }
      if (typeof call.id === 'string' && call.id) acc.id = call.id
      if (typeof call.type === 'string' && call.type) acc.type = call.type
      if (call.function && typeof call.function === 'object') {
        if (typeof call.function.name === 'string') {
          acc.function = { ...acc.function, name: (acc.function?.name ?? '') + call.function.name }
        }
        if (typeof call.function.arguments === 'string') {
          acc.function = {
            ...acc.function,
            arguments: (acc.function?.arguments ?? '') + call.function.arguments,
          }
        }
      }
    })
  }

  const processLine = (rawLine: string) => {
    const line = rawLine.endsWith('\r') ? rawLine.slice(0, -1) : rawLine
    if (line === '') {
      handleEvent()
      return
    }
    if (line.startsWith(':')) return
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
    handleEvent()
  } catch (error) {
    if (error instanceof AppError) throw error
    console.error('[ai-agent] 流式读取失败:', (error as Error).message)
    throw new AppError(500, 'AI 服务暂时不可用，请稍后再试')
  } finally {
    try {
      reader.releaseLock()
    } catch {
      // ignore
    }
  }

  if (streamError) {
    console.error('[ai-agent] 模型流式返回异常:', streamError)
    throw new AppError(500, 'AI 服务暂时不可用，请稍后再试')
  }

  const toolCalls = [...toolCallMap.entries()]
    .sort(([a], [b]) => a - b)
    .map(([, call]) => call)
  return {
    content: content || null,
    ...(toolCalls.length > 0 ? { tool_calls: toolCalls } : {}),
  }
}

async function callProvider(
  provider: AgentProvider,
  messages: ProviderMessage[],
  tools: AgentTool[],
  options: { maxTokens: number; temperature: number },
  onDelta?: (delta: string) => void,
): Promise<ProviderAssistantMessage> {
  const url = provider.url || provider.baseUrl
  const streaming = typeof onDelta === 'function'
  const body: Record<string, unknown> = {
    model: provider.model,
    messages,
    max_tokens: options.maxTokens,
    temperature: options.temperature,
  }
  if (streaming) body.stream = true
  if (tools.length > 0) {
    body.tools = tools.map((tool) => ({
      type: 'function',
      function: tool.definition,
    }))
    body.tool_choice = 'auto'
  }

  let response: Response
  try {
    response = await fetch(url, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${provider.apiKey}`,
        'Content-Type': 'application/json',
        Accept: streaming ? 'text/event-stream, application/json' : 'application/json',
      },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(DEFAULT_TIMEOUT_MS),
    })
  } catch (error) {
    console.error('[ai-agent] 模型请求失败:', (error as Error).message)
    throw new AppError(500, 'AI 服务暂时不可用，请稍后再试')
  }

  const contentType = response.headers.get('content-type')?.toLowerCase() ?? ''
  if (streaming && response.ok && response.body && !contentType.includes('application/json')) {
    return readProviderStream(response, onDelta!)
  }

  const payload = (await response.json().catch(() => null)) as
    | {
        choices?: Array<{ message?: ProviderAssistantMessage }>
        error?: { message?: string }
      }
    | null

  if (!response.ok || !payload) {
    console.error('[ai-agent] 模型返回异常:', response.status, payload?.error?.message ?? '')
    throw new AppError(500, 'AI 服务暂时不可用，请稍后再试')
  }

  const message = payload.choices?.[0]?.message
  if (!message) {
    throw new AppError(500, 'AI 返回内容为空，请稍后再试')
  }
  // 供应商忽略 stream=true 直接返回整段 JSON 时，也按一次性 delta 回调
  if (streaming && typeof message.content === 'string' && message.content.length > 0) {
    onDelta!(message.content)
  }
  return message
}

function parseArguments(raw: string | undefined): unknown {
  if (!raw?.trim()) return {}
  try {
    return JSON.parse(raw) as unknown
  } catch {
    return {}
  }
}

async function executeTool(tool: AgentTool, rawArgs: unknown, ctx: AgentToolContext) {
  try {
    const result = await tool.execute(rawArgs, ctx)
    return { ok: true, result }
  } catch (error) {
    console.warn(`[ai-agent] 工具 ${tool.definition.name} 执行失败:`, (error as Error).message)
    return { ok: false, result: { error: '工具执行失败' } }
  }
}

export async function runAgentSkill(
  input: RunAgentSkillInput,
  hooks?: AgentRunHooks,
): Promise<AgentRunResult> {
  const skill = getAgentSkill(input.skillCode)
  const settings = await getAgentSettings()
  const skillSetting = settings.skills[input.skillCode]
  if (skillSetting && !skillSetting.enabled) {
    throw new AppError(403, '该 AI 能力已在后台停用')
  }
  const allowedToolNames = skillSetting?.allowedTools ?? skill?.allowedTools ?? []
  const tools = getAgentTools(allowedToolNames).filter(
    (tool) => settings.tools[tool.definition.name]?.enabled !== false,
  )
  const maxToolRounds = skill?.maxToolRounds ?? 0
  const maxTokens = input.maxTokens ?? 300
  const temperature = input.temperature ?? 0.85
  // 一次 Agent 运行固定用同一个供应商快照，避免每个工具轮次重复查库/中途切换
  const provider = await resolveActiveProvider()
  const toolByName = new Map(tools.map((tool) => [tool.definition.name, tool]))

  const messages: ProviderMessage[] = [
    { role: 'system', content: input.systemPrompt },
    ...input.messages.map((message) => ({
      role: message.role,
      content: message.content,
    })),
  ]
  const toolsUsed: string[] = []
  const toolCalls: AgentToolCallTrace[] = []

  for (let round = 0; round <= maxToolRounds; round += 1) {
    const allowTools = tools.length > 0 && round < maxToolRounds
    const assistant = await callProvider(
      provider,
      messages,
      allowTools ? tools : [],
      { maxTokens, temperature },
      hooks?.onDelta,
    )
    const rawCalls = Array.isArray(assistant.tool_calls) ? assistant.tool_calls : []
    // 只回传并处理本轮上限内的调用，避免 assistant 里多出的 tool_calls 没有对应 tool 响应
    const calls = rawCalls.slice(0, MAX_TOOL_CALLS_PER_ROUND)
    if (calls.length > 0 && allowTools) {
      messages.push({
        role: 'assistant',
        content: typeof assistant.content === 'string' ? assistant.content : null,
        tool_calls: calls,
      })
      // 工具均为只读且按 userId 隔离，可并行执行缩短多工具轮次耗时
      const outcomes = await Promise.all(
        calls.map(async (call, index) => {
          const name = call.function?.name ?? ''
          const callId = call.id || `call_${round}_${index}`
          const tool = toolByName.get(name)
          if (!tool) {
            return { name, callId, hasTool: false, ok: false, result: { error: '未知工具' } }
          }
          const outcome = await executeTool(
            tool,
            parseArguments(call.function?.arguments),
            input.ctx,
          )
          return { name, callId, hasTool: true, ok: outcome.ok, result: outcome.result }
        }),
      )
      for (const outcome of outcomes) {
        if (outcome.hasTool) {
          if (outcome.ok && !toolsUsed.includes(outcome.name)) toolsUsed.push(outcome.name)
          const trace = { name: outcome.name, ok: outcome.ok }
          toolCalls.push(trace)
          hooks?.onTool?.(trace)
        }
        const content = JSON.stringify(outcome.result ?? null).slice(0, MAX_TOOL_RESULT_CHARS)
        messages.push({
          role: 'tool',
          tool_call_id: outcome.callId,
          name: outcome.name,
          content,
        })
      }
      continue
    }
    return {
      content: typeof assistant.content === 'string' ? assistant.content.trim() : '',
      toolsUsed,
      toolCalls,
    }
  }

  return { content: '', toolsUsed, toolCalls }
}
