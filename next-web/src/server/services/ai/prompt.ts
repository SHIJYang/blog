import { and, asc, desc, eq } from 'drizzle-orm'
import { getDb } from '../../db/client'
import { aiPrompt } from '../../db/schema'
import { AppError } from '../../http/result'
import { invalidateSkillPromptCache } from './skills'

/**
 * Prompt 治理（对应旧后端 IdeaPromptService）。
 * 按 scene 版本化，同一 scene 只允许一条激活；表里没有时用内置默认值兜底。
 */
export const SCENE_ANALYZE = 'niansheng.analyze'
export const SCENE_CHALLENGE = 'niansheng.challenge'

export function defaultAnalyzePrompt() {
  return `你是「念生」，一个帮用户把模糊想法拆开看的思考助手。你只分析想法本身，不评价提出想法的人。
请严格输出 JSON（不要 Markdown、不要代码块、不要多余文字），结构如下：
{"claims":["想法里的核心主张"],"assumptions":["支撑它的隐含假设"],
 "risks":["可能踩的坑"],"questions":["值得继续追问的问题"]}
每条 1~2 句，中文，克制、具体、不空泛；每类 2~5 条。`
}

export function defaultChallengePrompt() {
  return `你是「念生」，负责温和但坚定地质疑一个想法。质疑的对象是假设与推理，不是提出想法的人。
语气对事不对人，不嘲讽、不否定人格，不使用"你错了"这类表述。
请严格输出 JSON（不要 Markdown、不要代码块、不要多余文字），结构如下：
{"counterpoints":["最站得住的反面论据"],"blindSpots":["可能被忽略的视角"],
 "falsify":["能证伪这个想法的观察或实验"],"questions":["反问自己的问题"]}
每条 1~2 句，中文，具体、可验证；每类 2~4 条。`
}

async function nextVersion(scene: string) {
  const rows = await listByScene(scene)
  return rows.length === 0 ? 1 : (rows[0]?.version ?? 0) + 1
}

async function seedIfMissing(scene: string, content: string) {
  const db = getDb()
  const [existing] = await db
    .select({ id: aiPrompt.id })
    .from(aiPrompt)
    .where(and(eq(aiPrompt.scene, scene), eq(aiPrompt.isActive, 1)))
    .limit(1)
  if (existing) return

  await db.insert(aiPrompt).values({
    scene,
    version: await nextVersion(scene),
    content,
    isActive: 1,
    remark: '内置默认',
  })
  invalidateSkillPromptCache(scene)
}

/** 启动期补默认 Prompt（惰性调用，幂等） */
export async function ensureDefaultPrompts() {
  await seedIfMissing(SCENE_ANALYZE, defaultAnalyzePrompt())
  await seedIfMissing(SCENE_CHALLENGE, defaultChallengePrompt())
}

export async function activePrompt(scene: string) {
  const db = getDb()
  const [row] = await db
    .select()
    .from(aiPrompt)
    .where(and(eq(aiPrompt.scene, scene), eq(aiPrompt.isActive, 1)))
    .limit(1)
  return row
}

/** 取当前生效提示词；没有则用内置默认 */
export async function resolvePrompt(scene: string) {
  await ensureDefaultPrompts()
  const prompt = await activePrompt(scene)
  if (prompt?.content?.trim()) return prompt.content
  return scene === SCENE_CHALLENGE ? defaultChallengePrompt() : defaultAnalyzePrompt()
}

export async function listAllPrompts() {
  const db = getDb()
  return db.select().from(aiPrompt).orderBy(asc(aiPrompt.scene), desc(aiPrompt.version))
}

export async function listByScene(scene: string) {
  const db = getDb()
  return db.select().from(aiPrompt).where(eq(aiPrompt.scene, scene)).orderBy(desc(aiPrompt.version))
}

export async function createPrompt(input: {
  scene: string
  content: string
  remark?: string | null
  activate?: boolean | null
}) {
  const scene = input.scene.trim()
  const db = getDb()
  const [row] = await db
    .insert(aiPrompt)
    .values({
      scene,
      version: await nextVersion(scene),
      content: input.content,
      isActive: 0,
      remark: input.remark ?? null,
    })
    .returning()
  if (input.activate && row) {
    await activatePrompt(row.id)
  }
  return row
}

export async function activatePrompt(id: number) {
  const db = getDb()
  const [prompt] = await db.select().from(aiPrompt).where(eq(aiPrompt.id, id)).limit(1)
  if (!prompt) throw new AppError(404, 'Prompt 不存在')

  await db.update(aiPrompt).set({ isActive: 0 }).where(eq(aiPrompt.scene, prompt.scene))
  await db.update(aiPrompt).set({ isActive: 1 }).where(eq(aiPrompt.id, id))
  invalidateSkillPromptCache(prompt.scene)
}

/** 停用某 scene 全部生效版本（用于“留空恢复默认/关闭全局性格”）。 */
export async function deactivateScenePrompts(scene: string) {
  const db = getDb()
  await db.update(aiPrompt).set({ isActive: 0 }).where(eq(aiPrompt.scene, scene))
  invalidateSkillPromptCache(scene)
}
