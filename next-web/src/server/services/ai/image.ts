import { chat, imageMessage } from './client'

/**
 * 图像识别：多模态模型生成记忆标题 / 照片描述。
 */
const TITLE_SYSTEM = '你是一个温柔的记忆助手，擅长为照片起简洁有画面感的标题。'
const DESCRIBE_SYSTEM = '你是一个细心的观察者，请用2-3句话描述照片中的场景、人物、氛围，直接输出描述。'

function cleanTitle(raw: string | null | undefined) {
  if (!raw) return '我的记忆'
  let title = raw.replace(/["“”'‘’]/g, '').trim()
  if (title.length > 30) title = title.slice(0, 30)
  return title || '我的记忆'
}

export async function recognizeTitle(imageUrl: string): Promise<string> {
  try {
    const title = await chat(
      TITLE_SYSTEM,
      [imageMessage(imageUrl, '请用不超过15个字概括这张照片的核心内容，直接输出标题，不要加引号和标点，不要解释。')],
      50,
      0.7,
    )
    return cleanTitle(title)
  } catch (error) {
    console.warn('[memory] 图片标题识别失败，使用默认标题:', (error as Error).message)
    return '我的记忆'
  }
}

export async function describeImage(imageUrl: string): Promise<string> {
  try {
    return await chat(
      DESCRIBE_SYSTEM,
      [imageMessage(imageUrl, '请详细描述这张照片：场景、人物、动作、氛围、可能的故事。')],
      200,
      0.7,
    )
  } catch (error) {
    console.warn('[memory] 图片描述失败:', (error as Error).message)
    return ''
  }
}
