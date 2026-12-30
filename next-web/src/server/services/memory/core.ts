import { and, asc, desc, eq, sql } from 'drizzle-orm'
import { getDb } from '../../db/client'
import {
  memoryMessage,
  memoryNote,
  type MemoryMessageRow,
  type MemoryNoteRow,
} from '../../db/schema'
import { AppError } from '../../http/result'
import type { AuthUser } from '../../http/auth'
import { chat, embed } from '../ai/client'
import { runAgentSkill, type AgentToolCallTrace } from '../ai/agent-runtime'
import { isAgentSkillEnabled } from '../ai/settings'
import { resolveSkillPrompt } from '../ai/skills'
import { describeImage, recognizeTitle } from '../ai/image'
import {
  NOTE_KIND,
  NOTE_STATUS,
  PRIVACY_PRIVATE,
  PRIVACY_PUBLIC,
  PRIVACY_SEALED,
  formatDiary,
  splitEmotions,
} from './common'
import { extractEmotions, mergeIntoNote } from './emotion'
import { generateForMemory } from './insight'
import { requireSealedAccess } from './pin'
import {
  accessUrl,
  coverImageForAi,
  memoryPhotoDataUrl,
  saveMemoryPhoto,
} from './photo'
import { syncFromNote } from './projection'
import { ensureStat, onMemoryCondensed } from './stat'
import { mergeEmotions } from './emotion'
import { recall, storeEmbedding, type RecallVo } from './vector'

/**
 * 拾光核心业务（对应旧后端 MemoryCreateService + MemoryCoreService）。
 * 对话、凝聚、跨对话记忆注入（情绪锚点 + 时序羁绊 + 三级私藏权限）。
 */
const coverDescCache = new Map<number, string>()
const condensingLocks = new Set<number>()

export async function getOwnedNote(user: AuthUser, memoryId: number, request: Request) {
  const db = getDb()
  const [note] = await db
    .select()
    .from(memoryNote)
    .where(and(eq(memoryNote.id, memoryId), eq(memoryNote.isDeleted, 0)))
    .limit(1)

  if (!note) throw new AppError(404, '记忆不存在')
  if (note.userId !== user.id) {
    throw new AppError(403, '无权访问该记忆')
  }
  await requireSealedAccess(note, request)
  return note
}

async function refreshNote(memoryId: number) {
  const db = getDb()
  const [note] = await db.select().from(memoryNote).where(eq(memoryNote.id, memoryId)).limit(1)
  return note ?? null
}

// ==================== 创建 ====================

/** 上传照片创建记忆：受控存储 → AI 识别标题 → 初始化记忆 */
export async function createPhotoMemory(user: AuthUser, file: File) {
  const db = getDb()
  const [note] = await db
    .insert(memoryNote)
    .values({
      userId: user.id,
      kind: NOTE_KIND.PHOTO,
      status: NOTE_STATUS.NOT_STARTED,
      privacy: PRIVACY_PRIVATE,
      coverPhoto: '',
      coverThumb: '',
    })
    .returning()

  if (!note) throw new AppError(500, '记忆创建失败')

  const photo = await saveMemoryPhoto(file, user.id, note.id, 0)
  const url = accessUrl(photo) ?? ''
  await db
    .update(memoryNote)
    .set({ coverPhoto: url, coverThumb: url, updateTime: new Date() })
    .where(eq(memoryNote.id, note.id))

  let title = '我的记忆'
  try {
    title = await recognizeTitle(await memoryPhotoDataUrl(photo))
  } catch (error) {
    console.warn('[memory] AI 标题识别失败，使用默认标题:', (error as Error).message)
  }
  await db
    .update(memoryNote)
    .set({ autoTitle: title, updateTime: new Date() })
    .where(eq(memoryNote.id, note.id))

  try {
    const emotion = await extractEmotions(title)
    if (emotion) await mergeIntoNote(note.id, emotion)
  } catch (error) {
    console.warn('[memory] 照片情绪提取失败:', (error as Error).message)
  }

  await ensureStat(user.id)
  return (await refreshNote(note.id)) ?? note
}

/** 纯文本碎念：kind=2，一次输入即「已成念」，默认私密 */
export async function createFragment(
  user: AuthUser,
  input: { content?: string; title?: string; emotions?: string[]; privacy?: number },
) {
  const content = (input.content ?? '').trim()
  if (!content) throw new AppError(400, '碎念内容不能为空')
  if (content.length > 2000) throw new AppError(400, '碎念内容不能超过 2000 字')

  const privacy = input.privacy ?? PRIVACY_PRIVATE
  if (privacy !== PRIVACY_PUBLIC && privacy !== PRIVACY_PRIVATE) {
    throw new AppError(400, '碎念只支持 0(公开) 或 1(私密)')
  }

  const firstLine = (content.replace(/\r\n/g, '\n').split('\n')[0] ?? '').trim()
  const title = (input.title?.trim() || firstLine).slice(0, 128) || '碎念'

  const emotions = [...new Set((input.emotions ?? []).map((item) => item.trim()).filter(Boolean))].slice(
    0,
    12,
  )

  const db = getDb()
  const now = new Date()
  const [note] = await db
    .insert(memoryNote)
    .values({
      userId: user.id,
      kind: NOTE_KIND.FRAGMENT,
      status: NOTE_STATUS.CONDENSED,
      privacy,
      autoTitle: title,
      finalDiary: content,
      emotions,
      finishTime: now,
    })
    .returning()

  if (!note) throw new AppError(500, '碎念保存失败')

  try {
    const primaryEmotion = emotions[0] ?? null
    await storeEmbedding(user.id, note.id, title, `${title}\n${content}`, privacy, primaryEmotion)
  } catch (error) {
    console.warn('[memory] 碎念向量入库失败:', (error as Error).message)
  }

  await ensureStat(user.id)
  await syncFromNote(note)
  return note
}

// ==================== 对话 ====================

const TEXT_TITLE_SYSTEM = '你是「拾光」，擅长为一句心情起简洁有画面感的标题。'

/** 首行兜底标题：AI 不可用时保证标题非空 */
function fallbackTitle(content: string) {
  const firstLine = (content.replace(/\r\n/g, '\n').split('\n')[0] ?? '').trim()
  return firstLine.slice(0, 16) || '碎念'
}

/** AI 依据第一句话生成标题；失败或为空时取首行前 16 字 */
async function generateTextTitle(content: string) {
  try {
    const raw = await chat(
      TEXT_TITLE_SYSTEM,
      [`请用不超过15个字概括下面这句话的核心内容，直接输出标题，不要加引号和标点，不要解释：\n${content}`],
      50,
      0.7,
    )
    const title = (raw ?? '').replace(/["“”'‘’]/g, '').replace(/[\r\n]+/g, ' ').trim()
    if (!title) return fallbackTitle(content)
    return title.length > 30 ? title.slice(0, 30) : title
  } catch (error) {
    console.warn('[memory] 对话标题生成失败，使用首行兜底:', (error as Error).message)
    return fallbackTitle(content)
  }
}

/**
 * 文字开启对话：创建一条「未开始」的记忆，标题由 AI 依据第一句话生成。
 * 第一句由 /chat/send 记为对话首条消息并把状态推进为「对话中」；
 * 此处不落向量、不投影（尚未凝聚，没有正文）。
 */
export async function createTextMemory(user: AuthUser, input: { content?: string }) {
  const content = (input.content ?? '').trim()
  if (!content) throw new AppError(400, '内容不能为空')
  if (content.length > 2000) throw new AppError(400, '内容不能超过 2000 字')

  const title = await generateTextTitle(content)
  const db = getDb()
  const [note] = await db
    .insert(memoryNote)
    .values({
      userId: user.id,
      kind: NOTE_KIND.FRAGMENT,
      status: NOTE_STATUS.NOT_STARTED,
      privacy: PRIVACY_PRIVATE,
      autoTitle: title,
      coverPhoto: '',
      coverThumb: '',
      emotions: [],
    })
    .returning()

  if (!note) throw new AppError(500, '记忆创建失败')

  await ensureStat(user.id)
  return note
}

/** AI 开场白：沿用陪伴对话 Skill 的用户人设/后台 Prompt 版本 */
export async function getOpening(user: AuthUser, memoryId: number, request: Request) {
  const note = await getOwnedNote(user, memoryId, request)
  const title = note.autoTitle?.trim() || '这张照片'
  const fallback = '我把它收好了。这一刻，你愿意的话，随时说给自己听。'
  if (!(await isAgentSkillEnabled('shiguang.companion_chat'))) return fallback

  const basePrompt = await resolveSkillPrompt(
    'shiguang.companion_chat',
    '你是「拾光」，用户专属的私人时光收纳者。温柔、安静、通透、有同理心。',
    { userId: user.id },
  )
  const systemPrompt =
    basePrompt +
    `\n\n用户刚刚分享了一张照片（标题：${title}）。请用一两句自然、安静、留有回旋余地的话温柔收纳这一刻，` +
    '像安静陪伴一样表达『我看见了，我接住了』，不要追问、不要抛开放式问题、不打扰、不说教、不鸡汤、不总结。' +
    '不要使用表情符号以外的符号，不要输出标题，直接说内容。'

  try {
    return await chat(systemPrompt, [`我刚拍了张照片，收在这里。标题是：${title}`], 120, 0.85)
  } catch {
    return fallback
  }
}

function buildPrivacyContext(privacy: number | null) {
  const value = privacy ?? PRIVACY_PRIVATE
  if (value === PRIVACY_PUBLIC) {
    return '【本记忆隐私：公开】这一页是可以自然分享、被自在提及的记忆。\n'
  }
  if (value === PRIVACY_SEALED) {
    return '【本记忆隐私：封存】这一页是用户封存的心事，AI 只存档、绝不主动提及、绝不展开，只安静陪伴。\n'
  }
  return '【本记忆隐私：私密】这一页是用户私密的心事，只有用户和我知道，温和关联但从不外传、从不当面戳破。\n'
}

function buildMemoryEmotionContext(emotions: string[] | null | undefined) {
  if (!emotions || emotions.length === 0) return ''
  return `【这一页的情绪底色】${emotions.join(',')}。请温柔贴合这份情绪，不要用力渲染。\n`
}

async function buildPhotoContext(note: MemoryNoteRow | null) {
  if (!note?.coverPhoto?.trim()) return ''
  const cached = coverDescCache.get(note.id)
  if (cached !== undefined) {
    return cached ? `【当前这张照片（AI 视角）】${cached}\n` : ''
  }

  let description = ''
  try {
    const url = await coverImageForAi(note)
    if (url) description = await describeImage(url)
  } catch (error) {
    console.warn('[memory] 封面图描述失败:', (error as Error).message)
  }
  coverDescCache.set(note.id, description)
  return description ? `【当前这张照片（AI 视角）】${description}\n` : ''
}

async function buildHistoryText(memoryId: number, limit = 20) {
  const db = getDb()
  const rows = await db
    .select({ msgType: memoryMessage.msgType, content: memoryMessage.content })
    .from(memoryMessage)
    .where(and(eq(memoryMessage.memoryId, memoryId), eq(memoryMessage.isDeleted, 0)))
    .orderBy(desc(memoryMessage.createTime))
    .limit(limit)

  if (rows.length === 0) return ''
  const lines = rows.reverse().map((row) => {
    const who = row.msgType === 2 ? '拾光' : '用户'
    const content = row.content?.trim() || '（图片）'
    return `${who}：${content}`
  })
  return `【本次对话记录】\n${lines.join('\n')}`
}

function buildRecallText(recalls: RecallVo[]) {
  if (recalls.length === 0) return '（暂无）'
  return recalls
    .map((item) => {
      let line = `- ${item.title}`
      if (item.emotion?.trim()) line += `（曾带着「${item.emotion}」的情绪）`
      if (item.snippet?.trim()) line += `：${item.snippet}`
      return line
    })
    .join('\n')
}

export interface ChatMemoryStreamHooks {
  onDelta?: (delta: string) => void
  onTool?: (trace: AgentToolCallTrace) => void
}

/** 发送对话消息（情绪锚点 + 跨对话召回 + 三级隐私；传入 onDelta 时启用 SSE 流式） */
export async function chatWithMemory(
  user: AuthUser,
  memoryId: number,
  content: string,
  request: Request,
  hooks?: ChatMemoryStreamHooks,
) {
  const note = await getOwnedNote(user, memoryId, request)
  if (!(await isAgentSkillEnabled('shiguang.companion_chat'))) {
    throw new AppError(403, '拾光陪伴对话已在后台停用')
  }
  const db = getDb()

  const [userMessage] = await db
    .insert(memoryMessage)
    .values({
      memoryId,
      userId: user.id,
      msgType: 1,
      content,
    })
    .returning()

  // 关键路径只等「召回 + Prompt + 模型回复」；情绪识别与向量请求并行，
  // 不阻塞首条回复（情绪标签在回复返回前落库即可）。
  const emotionPromise = extractEmotions(content).catch(() => null)
  const embeddingPromise = embed(content).catch(() => null)
  const historyPromise = buildHistoryText(memoryId, 20)
  const photoPromise = buildPhotoContext(note)
  const promptPromise = resolveSkillPrompt('shiguang.companion_chat', undefined, {
    userId: user.id,
  })

  const recalls = await recall(
    user.id,
    content,
    primaryEmotionOf(note.emotions),
    await embeddingPromise,
  )
  const [history, photoContext, basePrompt] = await Promise.all([
    historyPromise,
    photoPromise,
    promptPromise,
  ])
  const recallText = buildRecallText(recalls)
  const privacyContext = buildPrivacyContext(note.privacy)
  const emotionContext = buildMemoryEmotionContext(note.emotions)
  const systemPrompt =
    basePrompt +
    privacyContext +
    emotionContext +
    photoContext +
    '【可参考的用户历史记忆（仅供情绪共鸣，温和自然地融入）】\n' +
    recallText +
    '\n' +
    '请用私人、松弛、口语化的语气回复，保留留白感，不用 markdown，单次回复不超过 150 字。'

  const userMessageText = `${history}\n\n用户说：${content}`
  let reply = ''
  let toolsUsed: string[] = []
  let streamedAny = false
  const streamHooks =
    hooks && (hooks.onDelta || hooks.onTool)
      ? {
          ...(hooks.onDelta
            ? {
                onDelta: (delta: string) => {
                  if (!delta) return
                  streamedAny = true
                  hooks.onDelta?.(delta)
                },
              }
            : {}),
          ...(hooks.onTool ? { onTool: hooks.onTool } : {}),
        }
      : undefined
  try {
    const result = await runAgentSkill(
      {
        skillCode: 'shiguang.companion_chat',
        systemPrompt,
        messages: [{ role: 'user', content: userMessageText }],
        ctx: { userId: user.id },
        maxTokens: 300,
        temperature: 0.85,
      },
      streamHooks,
    )
    reply = result.content
    toolsUsed = result.toolsUsed
  } catch (error) {
    // 能力被后台停用时直接返回，不让单轮对话兜底绕过 Skill 开关
    if (error instanceof AppError && error.code === 403) throw error
    // 已经流出部分文本后失败，不再补一段整文，直接交给上层报错
    if (streamedAny) {
      throw error instanceof AppError
        ? error
        : new AppError(500, 'AI 服务暂时不可用，请稍后再试')
    }
    // 供应商不支持 tools 或工具链异常时，保持旧版单轮对话可用
    console.warn('[memory] Agent 工具调用失败，降级单轮对话:', (error as Error).message)
    reply = await chat(systemPrompt, [userMessageText], 300, 0.85)
  }
  if (!reply.trim()) reply = '嗯，我在。'
  if (hooks?.onDelta && !streamedAny) hooks.onDelta(reply)

  const emotion = await emotionPromise
  const writes: Promise<unknown>[] = [
    db.insert(memoryMessage).values({
      memoryId,
      userId: user.id,
      msgType: 2,
      content: reply,
    }),
  ]
  if (emotion && userMessage) {
    writes.push(
      db
        .update(memoryMessage)
        .set({ emotion })
        .where(eq(memoryMessage.id, userMessage.id)),
      mergeIntoNote(memoryId, emotion),
    )
  }
  if (note.status === NOTE_STATUS.NOT_STARTED) {
    writes.push(
      db
        .update(memoryNote)
        .set({ status: NOTE_STATUS.CHATTING, updateTime: new Date() })
        .where(eq(memoryNote.id, memoryId)),
    )
  }
  await Promise.all(writes)

  return {
    reply,
    status: note.status === NOTE_STATUS.NOT_STARTED ? NOTE_STATUS.CHATTING : note.status,
    recalled: recalls.length > 0,
    relatedMemories: recalls,
    toolsUsed,
    emotion,
  }
}

/** 追加对话图片：受控存储 + AI 描述 + 情绪提取 */
export async function addChatImage(user: AuthUser, memoryId: number, file: File, request: Request) {
  await getOwnedNote(user, memoryId, request)

  const photo = await saveMemoryPhoto(file, user.id, memoryId, 0)
  let description = ''
  try {
    description = await describeImage(await memoryPhotoDataUrl(photo))
  } catch (error) {
    console.warn('[memory] 图片描述失败:', (error as Error).message)
  }

  const db = getDb()
  const [message] = await db
    .insert(memoryMessage)
    .values({
      memoryId,
      userId: user.id,
      msgType: 3,
      imgUrl: accessUrl(photo) ?? '',
      content: description,
    })
    .returning()

  if (message && description.trim()) {
    try {
      const emotion = await extractEmotions(description)
      if (emotion) {
        await db
          .update(memoryMessage)
          .set({ emotion })
          .where(eq(memoryMessage.id, message.id))
        await mergeIntoNote(memoryId, emotion)
      }
    } catch (error) {
      console.warn('[memory] 图片情绪提取失败:', (error as Error).message)
    }
  }

  return message
}

// ==================== 凝聚 ====================

function buildConversationText(messages: MemoryMessageRow[]) {
  return messages
    .map((message) => {
      const who = message.msgType === 2 ? '拾光' : '我'
      const content = message.content?.trim() || '（发了一张照片）'
      return `${who}：${content}`
    })
    .join('\n')
}

function primaryEmotionOf(emotions: string[] | null | undefined) {
  if (!emotions || emotions.length === 0) return null
  const first = emotions[0]?.trim()
  return first || null
}

/** 凝聚记忆生成日记（同一记忆并发互斥） */
export async function condenseMemory(
  user: AuthUser,
  memoryId: number,
  customTitle: string | null | undefined,
  request: Request,
) {
  if (condensingLocks.has(memoryId)) {
    throw new AppError(400, '该记忆正在凝聚中，请稍候')
  }
  condensingLocks.add(memoryId)
  try {
    return await condenseInternal(user, memoryId, customTitle, request)
  } catch (error) {
    if (error instanceof AppError) throw error
    console.error('[memory] 凝聚失败:', (error as Error).message)
    throw new AppError(500, `凝聚失败: ${(error as Error).message}`)
  } finally {
    condensingLocks.delete(memoryId)
  }
}

async function condenseInternal(
  user: AuthUser,
  memoryId: number,
  customTitle: string | null | undefined,
  request: Request,
) {
  const note = await getOwnedNote(user, memoryId, request)
  if (note.status === NOTE_STATUS.ABANDONED) {
    throw new AppError(400, '已废弃的记忆无法凝聚')
  }

  const db = getDb()
  const messages = await db
    .select()
    .from(memoryMessage)
    .where(and(eq(memoryMessage.memoryId, memoryId), eq(memoryMessage.isDeleted, 0)))
    .orderBy(asc(memoryMessage.createTime))

  if (messages.length === 0) {
    throw new AppError(400, '还没有任何内容，先和拾光聊聊吧')
  }

  let photoDesc = ''
  if (note.coverPhoto?.trim()) {
    try {
      const url = await coverImageForAi(note)
      if (url) photoDesc = await describeImage(url)
    } catch (error) {
      console.warn('[memory] 凝聚时封面图描述失败，忽略:', (error as Error).message)
    }
  }

  const conversation = buildConversationText(messages)
  let title = customTitle?.trim() || note.autoTitle?.trim() || ''
  if (!title) title = '我的时光'

  const emotionContext = buildMemoryEmotionContext(note.emotions)
  const prompt =
    '你是「拾光」，一颗替用户收藏日常的心。请根据下面的照片与对话，写一篇第一人称的私人时光存档（约 200-300 字）。\n' +
    '【文风铁律】\n' +
    '- 保留真实细碎、矫情、松弛、平淡，拒绝升华、拒绝感悟、拒绝说教、拒绝鸡汤。\n' +
    '- 不取悦任何人，只忠于今天的日常。写『不值得发朋友圈、却值得自己珍藏』的小事。\n' +
    '- 以「我」的视角，自然融入照片里的场景与对话里的真实情绪，不提及『用户/拾光/AI』。\n' +
    emotionContext +
    '【照片描述】\n' +
    (photoDesc.trim() ? photoDesc : '（无）') +
    '\n\n' +
    '【对话记录】\n' +
    conversation

  let aiDiary: string | null = null
  if (await isAgentSkillEnabled('shiguang.diary_condense')) {
    const diarySystemPrompt = await resolveSkillPrompt(
      'shiguang.diary_condense',
      '你是日记生成引擎，只输出日记正文。',
      { userId: user.id },
    )
    try {
      aiDiary = await chat(diarySystemPrompt, [prompt], 800, 0.8)
    } catch (error) {
      console.error('[memory] 凝聚日记生成失败，使用兜底文案:', (error as Error).message)
    }
  }
  if (!aiDiary?.trim()) {
    aiDiary = '翻到这些记录，发现今天其实发生了不少小事。有些日子看起来平淡，回头却都在发光。'
  }

  const diary = formatDiary(aiDiary, title)
  const now = new Date()

  await db
    .update(memoryNote)
    .set({
      finalDiary: diary,
      status: NOTE_STATUS.CONDENSED,
      finishTime: now,
      autoTitle: title,
      updateTime: now,
    })
    .where(eq(memoryNote.id, memoryId))

  try {
    const primaryEmotion = primaryEmotionOf(note.emotions)
    await storeEmbedding(
      user.id,
      memoryId,
      title,
      `${title}\n${diary}\n${conversation}`,
      note.privacy ?? PRIVACY_PRIVATE,
      primaryEmotion,
    )
  } catch (error) {
    console.warn('[memory] 凝聚向量入库失败:', (error as Error).message)
  }

  try {
    await generateForMemory(user.id, memoryId, title, diary, conversation)
  } catch (error) {
    console.warn('[memory] 知识点生成失败:', (error as Error).message)
  }

  try {
    await onMemoryCondensed(user.id)
  } catch (error) {
    console.error('[memory] 用户统计更新失败（不阻断凝聚）:', (error as Error).message)
  }

  try {
    await mergeEmotions(user.id)
  } catch (error) {
    console.warn('[memory] 情绪归并失败:', (error as Error).message)
  }

  const refreshed = await refreshNote(memoryId)
  if (refreshed) await syncFromNote(refreshed)
  return refreshed
}

export { refreshNote }
