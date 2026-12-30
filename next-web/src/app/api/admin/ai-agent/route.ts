import { connection } from 'next/server'
import { z } from 'zod'
import { requireRoles } from '@/server/http/auth'
import { handle, ok, AppError } from '@/server/http/result'
import { listAgentToolDefinitions } from '@/server/services/ai/agent-tools'
import {
  PERSONALITY_PROMPT_SCENE,
  listAgentSkills,
} from '@/server/services/ai/skills'
import {
  activePrompt,
  createPrompt,
  deactivateScenePrompts,
  listAllPrompts,
} from '@/server/services/ai/prompt'
import { getPersonaSettings, savePersonaSettings } from '@/server/services/ai/personas'
import { getAgentSettings, saveAgentSettings } from '@/server/services/ai/settings'

/**
 * AI 能力配置（Skill 启停 / 工具授权 / 只读工具全局开关 / 全局 AI 性格）。
 * 所有配置对 ADMIN 开放；Skill、Tool 定义仍由代码注册，后台只做开关与 Prompt 版本管理。
 */
const saveSchema = z.object({
  skills: z
    .array(
      z.object({
        code: z.string().trim().min(1),
        enabled: z.boolean(),
        allowedTools: z.array(z.string()).max(20),
      }),
    )
    .max(50)
    .optional(),
  tools: z
    .array(
      z.object({
        name: z.string().trim().min(1),
        enabled: z.boolean(),
      }),
    )
    .max(50)
    .optional(),
  personality: z.string().max(6000).optional(),
  personalityRemark: z.string().max(255).nullable().optional(),
  personas: z
    .object({
      defaultCode: z.string().trim().min(1).max(32),
      personas: z
        .array(
          z.object({
            code: z.string().trim().min(2).max(32),
            name: z.string().trim().min(1).max(30),
            tagline: z.string().max(60).optional(),
            description: z.string().max(200).optional(),
            prompt: z.string().trim().min(1).max(4000),
            enabled: z.boolean().optional(),
          }),
        )
        .min(1)
        .max(30),
    })
    .optional(),
})

type PromptView = {
  id: number
  version: number
  content: string
  remark: string | null
  createTime: Date
}

function promptView(row: {
  id: number
  version: number
  content: string
  remark: string | null
  createTime: Date
}): PromptView {
  return {
    id: row.id,
    version: row.version,
    content: row.content,
    remark: row.remark,
    createTime: row.createTime,
  }
}

async function buildAgentConfigView() {
  const [settings, allPrompts, personaSettings] = await Promise.all([
    getAgentSettings(),
    listAllPrompts(),
    getPersonaSettings(),
  ])
  const activeByScene = new Map<string, PromptView>()
  for (const row of allPrompts) {
    if (row.isActive === 1 && !activeByScene.has(row.scene)) {
      activeByScene.set(row.scene, promptView(row))
    }
  }

  const skills = listAgentSkills().map((skill) => {
    const setting = settings.skills[skill.code]
    return {
      code: skill.code,
      name: skill.name,
      scene: skill.scene,
      description: skill.description,
      outputMode: skill.outputMode,
      maxToolRounds: skill.maxToolRounds,
      defaultPrompt: skill.defaultPrompt,
      defaultTools: [...skill.allowedTools],
      enabled: setting?.enabled ?? true,
      allowedTools: setting?.allowedTools ?? [...skill.allowedTools],
      activePrompt: activeByScene.get(skill.scene) ?? null,
    }
  })

  const tools = listAgentToolDefinitions().map((definition) => ({
    name: definition.name,
    description: definition.description,
    parameters: definition.parameters,
    readOnly: true,
    enabled: settings.tools[definition.name]?.enabled ?? true,
  }))

  return {
    skills,
    tools,
    personas: personaSettings,
    personality: activeByScene.get(PERSONALITY_PROMPT_SCENE) ?? null,
  }
}

export async function GET(request: Request) {
  await connection()
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    return ok(await buildAgentConfigView())
  })
}

export async function PUT(request: Request) {
  await connection()
  return handle(async () => {
    await requireRoles(request, ['ADMIN'])
    const raw = await request.json().catch(() => {
      throw new AppError(400, '请求体不是合法 JSON')
    })
    const parsed = saveSchema.safeParse(raw)
    if (!parsed.success) {
      throw new AppError(400, 'AI 能力配置参数不合法')
    }

    if (parsed.data.skills !== undefined || parsed.data.tools !== undefined) {
      await saveAgentSettings({
        ...(parsed.data.skills !== undefined ? { skills: parsed.data.skills } : {}),
        ...(parsed.data.tools !== undefined ? { tools: parsed.data.tools } : {}),
      })
    }

    if (parsed.data.personas !== undefined) {
      await savePersonaSettings({
        defaultCode: parsed.data.personas.defaultCode,
        personas: parsed.data.personas.personas.map((item) => ({
          code: item.code,
          name: item.name,
          tagline: item.tagline ?? '',
          description: item.description ?? '',
          prompt: item.prompt,
          enabled: item.enabled !== false,
        })),
      })
    }

    if (parsed.data.personality !== undefined) {
      const content = parsed.data.personality.trim()
      const current = await activePrompt(PERSONALITY_PROMPT_SCENE)
      if (!content) {
        if (current) {
          await deactivateScenePrompts(PERSONALITY_PROMPT_SCENE)
        }
      } else if (current?.content?.trim() !== content) {
        await createPrompt({
          scene: PERSONALITY_PROMPT_SCENE,
          content,
          remark: parsed.data.personalityRemark?.trim() || '管理后台 · AI 性格',
          activate: true,
        })
      }
    }

    return ok(await buildAgentConfigView())
  })
}
