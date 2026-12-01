import 'package:markdown/markdown.dart' as md;

/// 文章正文格式归一。
///
/// 后端下发的 content 有三种形态（与 Vue 端 `utils/markdown.js` 对齐）：
/// 1. 富文本 HTML —— 原样返回；
/// 2. 整篇被 HTML 转义的富文本（旧数据）—— 解回 HTML 后返回；
/// 3. markdown 源码，可能被压平成单行 —— 还原换行与实体后按 GFM 渲染。
String articleContentToHtml(String raw) {
  final content = raw.trim();
  if (content.isEmpty) return '';
  if (_looksLikeEscapedHtml(content)) return _unescape(content);
  if (_looksLikeHtml(content)) return content;
  final text = _restoreLines(_unescape(content));
  return md.markdownToHtml(text, extensionSet: md.ExtensionSet.gitHubFlavored);
}

/// 块级 HTML 标签：只有这些才算富文本（`<br>`、`<img>` 这类内联标签
/// 可能混在 markdown 里，不能据此判定整篇是 HTML）。
final _blockHtmlHint = RegExp(
  r'<(p|div|h[1-6]|ul|ol|li|table|blockquote|pre|section|figure|figcaption|hr)\b[^>]*>',
  caseSensitive: false,
);

/// markdown 块级标记：命中任一说明更像 md 源码。
final _markdownBlockHint = RegExp(
  r'(^|\n)[ \t]{0,3}(#{1,6}[ \t]|```|~~~|>[ \t]?|[-*+][ \t]|\d{1,3}[.)][ \t])',
  multiLine: true,
);

/// 被转义的块级 HTML（`&lt;p&gt;...`）。
final _escapedHtmlHint = RegExp(
  r'&lt;(p|div|h[1-6]|ul|ol|table|blockquote|pre|section|figure)\b',
  caseSensitive: false,
);

bool _looksLikeHtml(String text) =>
    _blockHtmlHint.hasMatch(text) && !_markdownBlockHint.hasMatch(text);

bool _looksLikeEscapedHtml(String text) =>
    !_blockHtmlHint.hasMatch(text) && _escapedHtmlHint.hasMatch(text);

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

/// 压平成单行时补回换行：只处理标题 / 代码围栏 / 引用这类块级标记，
/// 列表与普通句子里的符号容易被误伤，不做猜测。
String _restoreLines(String text) {
  var out = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (out.contains('\n')) return out;
  out = out.replaceAllMapped(RegExp(r'\s+(#{1,6}\s)'), (m) => '\n\n${m[1]}');
  out = out.replaceAllMapped(RegExp(r'\s+(```|~~~)'), (m) => '\n\n${m[1]}');
  out = out.replaceAllMapped(RegExp(r'\s+(>\s)'), (m) => '\n${m[1]}');
  return out;
}
