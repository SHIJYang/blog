import 'package:material_ui/material_ui.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

import '../../../core/theme/app_theme.dart';
import 'authed_image.dart';

/// 文章正文渲染：把后端下发的 HTML 转成可读的 Flutter 组件。
///
/// 只覆盖博客实际出现的块级元素（标题 / 段落 / 列表 / 引用 / 代码 / 图片），
/// 不引 WebView，也不做完整 HTML 规范支持；未知标签按文本递归处理。
class HtmlContent extends StatelessWidget {
  const HtmlContent({super.key, required this.html, this.token});

  final String html;

  /// 受控图片（相对路径 /api/memory/photo/...）需要带 JWT。
  final String? token;

  @override
  Widget build(BuildContext context) {
    if (html.trim().isEmpty) return const SizedBox.shrink();
    final fragment = html_parser.parseFragment(html);
    final blocks = _buildBlocks(fragment.nodes, context);
    if (blocks.isEmpty) {
      return Text(
        fragment.text?.trim() ?? '',
        style: Theme.of(context).textTheme.bodyLarge,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }

  List<Widget> _buildBlocks(List<dom.Node> nodes, BuildContext context) {
    final out = <Widget>[];
    for (final node in nodes) {
      final widgets = _buildNode(node, context);
      out.addAll(widgets);
    }
    return out;
  }

  List<Widget> _buildNode(dom.Node node, BuildContext context) {
    if (node is dom.Text) {
      final text = node.text.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (text.isEmpty) return const [];
      return [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: SelectableText(
            text,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      ];
    }
    if (node is! dom.Element) return const [];

    final theme = Theme.of(context);
    final name = node.localName;
    switch (name) {
      case 'h1':
      case 'h2':
      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        final size = switch (name) {
          'h1' => 26.0,
          'h2' => 21.0,
          'h3' => 18.0,
          _ => 16.0,
        };
        final style = AppFonts.serif(
          size,
          weight: FontWeight.w600,
          color: AppColors.textPrimary,
          height: 1.35,
        );
        // 一级 / 二级标题加金色下划线，形成编辑部式的章节层级
        final accent = switch (name) {
          'h1' => 44.0,
          'h2' => 28.0,
          _ => 0.0,
        };
        return [
          Padding(
            padding: EdgeInsets.only(
              top: name == 'h1' ? AppSpacing.xl : AppSpacing.lg,
              bottom: accent > 0 ? AppSpacing.sm : AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SelectableText.rich(
                  TextSpan(
                    style: style,
                    children: _inlineSpans(node.nodes, style, context),
                  ),
                ),
                if (accent > 0) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    width: accent,
                    height: 2,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.code),
                      gradient: AppColors.brandText,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ];
      case 'p':
        final images = _images(node, context);
        return [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: SelectableText.rich(
              TextSpan(
                style: theme.textTheme.bodyLarge,
                children: _inlineSpans(
                  node.nodes,
                  theme.textTheme.bodyLarge ?? const TextStyle(),
                  context,
                ),
              ),
            ),
          ),
          ...images,
        ];
      case 'ul':
      case 'ol':
        return [_buildList(node, context, ordered: name == 'ol')];
      case 'blockquote':
        return [
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            decoration: BoxDecoration(
              color: AppColors.primarySoft.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: const Border(
                left: BorderSide(color: AppColors.primary, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: _buildBlocks(node.nodes, context),
            ),
          ),
        ];
      case 'pre':
        final code = node.text.trimRight();
        if (code.isEmpty) return const [];
        final language = _codeLanguage(node);
        return [
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (language.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: 6,
                    ),
                    decoration: const BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: AppColors.borderSubtle),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.code,
                          size: 13,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          language.toUpperCase(),
                          style: AppFonts.mono(
                            size: 10,
                            color: AppColors.textMuted,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SelectableText(
                      code,
                      style: AppFonts.mono(
                        size: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ];
      case 'table':
        final rows = node.querySelectorAll('tr');
        if (rows.isEmpty) return const [];
        var cols = 0;
        for (final row in rows) {
          if (row.children.length > cols) cols = row.children.length;
        }
        final tableText = theme.textTheme.bodyMedium ?? const TextStyle();
        return [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.button),
              child: Table(
                border: TableBorder.all(color: AppColors.border),
                defaultVerticalAlignment: TableCellVerticalAlignment.top,
                children: [
                  for (final row in rows)
                    TableRow(
                      children: [
                        for (var i = 0; i < cols; i++)
                          if (i < row.children.length)
                            Container(
                              color: row.children[i].localName == 'th'
                                  ? AppColors.primarySoft
                                  : null,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.sm,
                              ),
                              child: SelectableText.rich(
                                TextSpan(
                                  style: row.children[i].localName == 'th'
                                      ? tableText.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.primaryStrong,
                                        )
                                      : tableText,
                                  children: _inlineSpans(
                                    row.children[i].nodes,
                                    tableText,
                                    context,
                                  ),
                                ),
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ];
      case 'hr':
        return const [
          Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Divider(),
          ),
        ];
      case 'img':
        return _images(node, context);
      case 'figure':
        return [
          ..._buildBlocks(node.nodes, context),
          ..._images(node, context),
        ];
      case 'figcaption':
        final caption = node.text.trim();
        if (caption.isEmpty) return const [];
        return [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              caption,
              textAlign: TextAlign.center,
              style: AppFonts.mono(size: 11, color: AppColors.textMuted),
            ),
          ),
        ];
      default:
        // 未知容器（div / section / table 等）：继续往下拆。
        final nested = _buildBlocks(node.nodes, context);
        if (nested.isNotEmpty) return nested;
        final text = node.text.trim();
        if (text.isEmpty) return const [];
        return [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: SelectableText(text, style: theme.textTheme.bodyLarge),
          ),
        ];
    }
  }

  /// 列表：支持嵌套与 `- [x]` 任务列表。
  Widget _buildList(
    dom.Element list,
    BuildContext context, {
    required bool ordered,
    int depth = 0,
  }) {
    final theme = Theme.of(context);
    final bodyStyle = theme.textTheme.bodyLarge ?? const TextStyle();
    final items = list.children.where((e) => e.localName == 'li').toList();
    return Padding(
      padding: EdgeInsets.only(
        left: depth == 0 ? 0 : AppSpacing.md,
        bottom: depth == 0 ? AppSpacing.md : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 26,
                    child: _buildMarker(
                      items[i],
                      context,
                      ordered: ordered,
                      index: i,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText.rich(
                          TextSpan(
                            style: bodyStyle,
                            children: _inlineSpans(
                              items[i].nodes
                                  .where(
                                    (n) =>
                                        !(n is dom.Element &&
                                            (n.localName == 'ul' ||
                                                n.localName == 'ol')),
                                  )
                                  .toList(),
                              bodyStyle,
                              context,
                            ),
                          ),
                        ),
                        for (final nested in items[i].children.where(
                          (e) => e.localName == 'ul' || e.localName == 'ol',
                        ))
                          Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: _buildList(
                              nested,
                              context,
                              ordered: nested.localName == 'ol',
                              depth: depth + 1,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMarker(
    dom.Element item,
    BuildContext context, {
    required bool ordered,
    required int index,
  }) {
    final checkbox = item.querySelector('input[type="checkbox"]');
    if (checkbox != null) {
      final checked = checkbox.attributes.containsKey('checked');
      return Icon(
        checked ? Icons.check_box : Icons.check_box_outline_blank,
        size: 16,
        color: checked ? AppColors.primary : AppColors.textMuted,
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Text(
        ordered ? '${index + 1}.' : '·',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }

  /// 代码块语言：`<pre><code class="language-dart">` → dart。
  static String _codeLanguage(dom.Element pre) {
    final className = pre.querySelector('code')?.attributes['class'] ?? '';
    final match = RegExp(r'language-([\w+#.-]+)').firstMatch(className);
    return match?.group(1) ?? '';
  }

  /// 段落内嵌图片：作为独立块跟在文字后面。
  List<Widget> _images(dom.Element element, BuildContext context) {
    final images = <Widget>[];
    for (final img in element.querySelectorAll('img')) {
      final src = img.attributes['src']?.trim();
      if (src == null || src.isEmpty) continue;
      final caption =
          (img.attributes['alt'] ?? img.attributes['title'] ?? '').trim();
      images.add(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: AuthedImage(
                  url: src,
                  token: token,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              if (caption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    caption,
                    textAlign: TextAlign.center,
                    style: AppFonts.mono(
                      size: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return images;
  }

  /// 行内元素（strong / em / code / a / br）→ TextSpan。
  List<InlineSpan> _inlineSpans(
    List<dom.Node> nodes,
    TextStyle base,
    BuildContext context,
  ) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      if (node is dom.Text) {
        if (node.text.isEmpty) continue;
        spans.add(TextSpan(text: node.text));
        continue;
      }
      if (node is! dom.Element) continue;
      if (node.localName == 'br') {
        spans.add(const TextSpan(text: '\n'));
        continue;
      }
      if (node.localName == 'img') continue;
      final childStyle = switch (node.localName) {
        'strong' || 'b' => base.copyWith(fontWeight: FontWeight.w700),
        'em' || 'i' => base.copyWith(fontStyle: FontStyle.italic),
        'del' || 's' || 'strike' => base.copyWith(
          decoration: TextDecoration.lineThrough,
        ),
        'code' => base.copyWith(
          fontFamily: 'monospace',
          fontSize: (base.fontSize ?? 15) - 2,
          color: AppColors.primaryStrong,
          backgroundColor: AppColors.surface,
        ),
        'mark' => base.copyWith(
          backgroundColor: AppColors.primarySoft,
          color: AppColors.primaryStrong,
        ),
        'kbd' => base.copyWith(
          fontFamily: 'monospace',
          fontSize: (base.fontSize ?? 15) - 2,
          color: AppColors.textPrimary,
          backgroundColor: AppColors.surface,
        ),
        'a' => base.copyWith(
          color: AppColors.primary,
          decoration: TextDecoration.underline,
          decorationColor: AppColors.primary,
        ),
        _ => base,
      };
      spans.addAll(_inlineSpans(node.nodes, childStyle, context));
    }
    return spans;
  }
}
