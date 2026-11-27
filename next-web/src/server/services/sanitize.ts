import sanitizeHtml from 'sanitize-html'

/**
 * 与旧后端 JsoupUtils 对齐：富文本白名单 + 纯文本摘要。
 */
export function cleanHtml(content: string): string {
  return sanitizeHtml(content, {
    allowedTags: [
      'a', 'b', 'blockquote', 'br', 'caption', 'cite', 'code', 'col', 'colgroup',
      'dd', 'div', 'dl', 'dt', 'em', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'i',
      'img', 'li', 'ol', 'p', 'pre', 'q', 'small', 'span', 'strike', 'strong',
      'sub', 'sup', 'table', 'tbody', 'td', 'tfoot', 'th', 'thead', 'tr', 'u', 'ul',
    ],
    allowedAttributes: {
      a: ['href', 'title', 'target', 'rel'],
      img: ['src', 'alt', 'title', 'width', 'height'],
      span: ['style'],
      code: ['class'],
    },
    allowedSchemes: ['http', 'https', 'mailto'],
    transformTags: {
      a: (tagName, attribs) => ({
        tagName,
        attribs: { ...attribs, rel: 'nofollow noopener noreferrer' },
      }),
    },
  })
}

export function cleanToPlainText(content: string): string {
  return sanitizeHtml(content, { allowedTags: [], allowedAttributes: {} }).trim()
}
