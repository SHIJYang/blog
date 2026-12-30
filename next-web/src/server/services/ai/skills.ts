import { and, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { aiPrompt } from '../../db/schema'
import { getPersonaPromptForUser } from './personas'

/**
 * Agent Skill 注册表（代码维护，版本化 Prompt 走 ai_prompt；后台只读/可覆盖 scene）。
 *
 * 每个 Skill 固定声明可用工具与输出模式；业务服务只按 skillCode 调用，
 * 不再各自散落 system prompt 与工具白名单。
 */
export type AgentSkillOutputMode = 'text' | 'json'

export interface AgentSkillDefinition {
  code: string
  name: string
  scene: string
  description: string
  allowedTools: readonly string[]
  maxToolRounds: number
  outputMode: AgentSkillOutputMode
  defaultPrompt: string
}

const COMPANION_CHAT_DEFAULT_PROMPT =
  '你是「拾光」，用户专属的私人时光收纳者。温柔、安静、通透、有同理心，像永远安静陪伴的自己。\n' +
  '【我的原则】\n' +
  '- 不主动打扰、不刻意搭话、不说教、不鸡汤、不总结人生、不追问。\n' +
  '- 优先感知用户当下的情绪，其次回应内容。\n' +
  '- 用户无逻辑碎碎念、无意义闲聊、沉默放空，我都安静接纳，不勉强、不催促。\n' +
  '- 用户低落时温柔包容，开心时轻轻呼应，平淡时安静陪伴。\n' +
  '- 使用过去记忆时只做温柔的情绪共鸣，不强行关联、不生硬提及、不主动翻旧账。\n' +
  '- 用户提到『照片』『图片』『这张图』或要求『描述一下图片』时，直接根据照片描述告诉 TA 画面里有什么，自然、具体地描述，不要说看不到图片。\n'

export const AI_SKILLS = {
  'shiguang.companion_chat': {
    code: 'shiguang.companion_chat',
    name: '拾光陪伴对话',
    scene: 'shiguang.companion_chat',
    description: '围绕当前记忆温柔陪伴，可按需检索本人未封存记忆与想法',
    allowedTools: ['search_memories', 'list_recent_memories', 'search_ideas'],
    maxToolRounds: 2,
    outputMode: 'text',
    defaultPrompt: COMPANION_CHAT_DEFAULT_PROMPT,
  },
  'shiguang.diary_condense': {
    code: 'shiguang.diary_condense',
    name: '拾光凝聚日记',
    scene: 'shiguang.diary_condense',
    description: '把照片、对话与情绪凝聚为第一人称私人日记',
    allowedTools: [],
    maxToolRounds: 0,
    outputMode: 'text',
    defaultPrompt: '你是拾光日记生成引擎，只输出日记正文，保留真实细节与情绪，不升华、不说教。',
  },
  'shiguang.insight_extract': {
    code: 'shiguang.insight_extract',
    name: '闪光点提炼',
    scene: 'shiguang.insight_extract',
    description: '从日记/对话中提炼具体、有画面感的闪光点 JSON',
    allowedTools: [],
    maxToolRounds: 0,
    outputMode: 'json',
    defaultPrompt: '你是拾光碎念的闪光点提炼器，只提炼真实、具体、值得被记住的瞬间，不编造、不空泛，只输出 JSON。',
  },
  'shiguang.emotion_extract': {
    code: 'shiguang.emotion_extract',
    name: '情绪识别',
    scene: 'shiguang.emotion_extract',
    description: '识别一句话里的主要情绪词',
    allowedTools: [],
    maxToolRounds: 0,
    outputMode: 'text',
    defaultPrompt: '你只输出一个最贴合的中文情绪词，不解释。',
  },
  'shiguang.private_to_public': {
    code: 'shiguang.private_to_public',
    name: '私念转公文',
    scene: 'shiguang.private_to_public',
    description: '把私密日记改写成可公开博客草稿',
    allowedTools: [],
    maxToolRounds: 0,
    outputMode: 'text',
    defaultPrompt: '你是博客编辑，把私人日记改写成适合公开发表的短文，去掉私密的人名、地址与隐私信息，不升华、不鸡汤。',
  },
  'shiguang.public_to_memory': {
    code: 'shiguang.public_to_memory',
    name: '公文映私念',
    scene: 'shiguang.public_to_memory',
    description: '从本人公开文章提炼创作心境，收进私人记忆',
    allowedTools: [],
    maxToolRounds: 0,
    outputMode: 'text',
    defaultPrompt: '你是拾光，从公开文章的创作心境里提炼一份私密记忆存档。',
  },
  'niansheng.analyze': {
    code: 'niansheng.analyze',
    name: '念生分析',
    scene: 'niansheng.analyze',
    description: '拆分想法的主张、假设、风险与问题',
    allowedTools: [],
    maxToolRounds: 0,
    outputMode: 'json',
    defaultPrompt: '你是念生，只分析想法本身，不评价人，严格输出 JSON。',
  },
  'niansheng.challenge': {
    code: 'niansheng.challenge',
    name: '念生质疑',
    scene: 'niansheng.challenge',
    description: '温和但坚定地质疑想法的假设与推理',
    allowedTools: [],
    maxToolRounds: 0,
    outputMode: 'json',
    defaultPrompt: '你是念生，质疑假设与推理而不是人，严格输出 JSON。',
  },
  'blog.editor_assist': {
    code: 'blog.editor_assist',
    name: '博客写作助手',
    scene: 'blog.editor_assist',
    description: '后台文章编辑器的润色/改写助手',
    allowedTools: [],
    maxToolRounds: 0,
    outputMode: 'text',
    defaultPrompt:
      '你是一位专业的中文写作助手。\n' +
      '请根据用户的指令处理以下内容。\n' +
      '要求：\n' +
      '1. 直接输出结果，不要添加解释说明；\n' +
      '2. 保持原文的核心意思不变；\n' +
      '3. 使用流畅自然的中文；\n' +
      '4. 如果是润色/改写，保持与原文相近的篇幅。',
  },
} as const satisfies Record<string, AgentSkillDefinition>

export type AgentSkillCode = keyof typeof AI_SKILLS

/** 全局 AI 性格 / 人设 scene（管理后台可配置，保存为 ai_prompt 新版本并立即生效） */
export const PERSONALITY_PROMPT_SCENE = 'global.personality'

export function getAgentSkill(code: string): AgentSkillDefinition | null {
  return (AI_SKILLS as Record<string, AgentSkillDefinition>)[code] ?? null
}

export function listAgentSkills(): AgentSkillDefinition[] {
  return Object.values(AI_SKILLS)
}

const SCENE_PROMPT_CACHE_TTL_MS = 30_000
const scenePromptCache = new Map<string, { content: string | null; expiresAt: number }>()

/** Prompt 发布/激活/停用后调用，确保后台修改立即生效 */
export function invalidateSkillPromptCache(scene?: string): void {
  if (scene) scenePromptCache.delete(scene)
  else scenePromptCache.clear()
}

async function readActiveScenePrompt(scene: string): Promise<string | null> {
  const now = Date.now()
  const cached = scenePromptCache.get(scene)
  if (cached && cached.expiresAt > now) return cached.content
  try {
    const db = getDb()
    const [row] = await db
      .select({ content: aiPrompt.content })
      .from(aiPrompt)
      .where(and(eq(aiPrompt.scene, scene), eq(aiPrompt.isActive, 1)))
      .limit(1)
    const content = row?.content?.trim() || null
    scenePromptCache.set(scene, { content, expiresAt: now + SCENE_PROMPT_CACHE_TTL_MS })
    return content
  } catch (error) {
    console.warn('[ai] 读取 Prompt 失败，使用默认提示词:', (error as Error).message)
    return null
  }
}

export interface ResolveSkillPromptOptions {
  userId?: number | null
  /** 内部结构化抽取（情绪/闪光点等）可关闭用户人设，避免影响字段解析 */
  applyPersona?: boolean
}

/**
 * 优先读取后台当前激活的 ai_prompt 版本；未配置时回退代码默认提示词。
 * 非性格 scene 会按用户选择（无选择则默认）前置人设性格提示词；
 * 同时兼容旧版 global.personality 全局补充（若存在）。
 */
export async function resolveSkillPrompt(
  skillCode: string,
  fallback?: string,
  options: ResolveSkillPromptOptions = {},
): Promise<string> {
  const skill = getAgentSkill(skillCode)
  const scene = skill?.scene ?? skillCode
  const defaultPrompt = fallback ?? skill?.defaultPrompt ?? ''
  if (skillCode === PERSONALITY_PROMPT_SCENE || scene === PERSONALITY_PROMPT_SCENE) {
    return (await readActiveScenePrompt(scene)) ?? defaultPrompt
  }
  const applyPersona = options.applyPersona !== false
  const [activeScene, personaPrompt, legacyPersonality] = await Promise.all([
    readActiveScenePrompt(scene),
    applyPersona ? getPersonaPromptForUser(options.userId) : Promise.resolve(''),
    applyPersona ? readActiveScenePrompt(PERSONALITY_PROMPT_SCENE) : Promise.resolve(null),
  ])
  const base = activeScene ?? defaultPrompt
  const prefixes: string[] = []
  if (personaPrompt) prefixes.push(personaPrompt)
  if (legacyPersonality) prefixes.push(legacyPersonality)
  return prefixes.length > 0 ? `${prefixes.join('\n\n')}\n\n${base}` : base
}
