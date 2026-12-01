import 'package:markdown/markdown.dart' as md;

/// 文章正文格式归一。
///
/// 后端下发的 content 有两种形态（与 Vue 端 `utils/markdown.js` 对齐）：
/// 1. 富文本 HTML —— 原样返回；
/// 2. markdown 源码，且可能被 HTML 转义（`>` 变成 `&gt;`）或压平成单行。
///
/// markdown 分支先还原换行与实体，再渲染成 HTML，交给 `HtmlContent` 展示。
String articleContentToHtml(String raw) {
  final content = raw.trim();
  if (content.isEmpty) return '';
  if (_looksLikeHtml(content)) return content;
  final text = _unescape(_restoreLines(content));
  return md.markdownToHtml(text, extensionSet: md.ExtensionSet.gitHubFlavored);
}

final _htmlHint = RegExp(
  r'<(p|div|h[1-6]|img|br|ul|ol|table|blockquote|pre|section|figure|a|span|strong|em)\b[^>]*>',
  caseSensitive: false,
);

bool _looksLikeHtml(String text) => _htmlHint.hasMatch(text);

const _entities = {
  '&lt;': '<',
  '&gt;': '>',
  '&quot;': '"',
  '&#39;': "'",
  '&#x27;': "'",
  '&apos;': "'",
  '&nbsp;': ' ',
};

/// `&amp;` 放最后，避免 `&amp;gt;` 被二次解码。
String _unescape(String text) {
  var out = text;
  for (final entry in _entities.entries) {
    out = out.replaceAll(entry.key, entry.value);
  }
  return out.replaceAll('&amp;', '&');
}

/// 压平成单行时，在标题/代码围栏前补回换行；保留真实换行的原文不动。
String _restoreLines(String text) {
  var out = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (out.contains('\n')) return out;
  out = out.replaceAllMapped(RegExp(r'\s+(#{1,6}\s)'), (m) => '\n\n${m[1]}');
  out = out.replaceAllMapped(RegExp(r'\s+(```)'), (m) => '\n\n${m[1]}');
  return out;
}
