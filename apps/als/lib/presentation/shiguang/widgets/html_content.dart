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
        return [
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.lg,
              bottom: AppSpacing.sm,
            ),
            child: SelectableText.rich(
              TextSpan(
                style: AppFonts.serif(
                  size,
                  weight: FontWeight.w600,
                  color: AppColors.textPrimary,
                  height: 1.4,
                ),
                children: _inlineSpans(
                  node.nodes,
                  AppFonts.serif(
                    size,
                    weight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  context,
                ),
              ),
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
        final ordered = name == 'ol';
        final items = node.children.where((e) => e.localName == 'li').toList();
        return [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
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
                          child: Text(
                            ordered ? '${i + 1}.' : '·',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                        Expanded(
                          child: SelectableText.rich(
                            TextSpan(
                              style: theme.textTheme.bodyLarge,
                              children: _inlineSpans(
                                items[i].nodes,
                                theme.textTheme.bodyLarge ?? const TextStyle(),
                                context,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ];
      case 'blockquote':
        return [
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.only(left: AppSpacing.md),
            decoration: const BoxDecoration(
              border: Border(
                left: BorderSide(color: AppColors.primaryMedium, width: 3),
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
        return [
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SelectableText(
                code,
                style: AppFonts.mono(size: 13, color: AppColors.textPrimary),
              ),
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
                border: TableBorder.all(color: AppColors.borderSubtle),
                defaultVerticalAlignment: TableCellVerticalAlignment.top,
                children: [
                  for (final row in rows)
                    TableRow(
                      children: [
                        for (var i = 0; i < cols; i++)
                          if (i < row.children.length)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              child: SelectableText.rich(
                                TextSpan(
                                  style: row.children[i].localName == 'th'
                                      ? tableText.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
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

  /// 段落内嵌图片：作为独立块跟在文字后面。
  List<Widget> _images(dom.Element element, BuildContext context) {
    final images = <Widget>[];
    for (final img in element.querySelectorAll('img')) {
      final src = img.attributes['src']?.trim();
      if (src == null || src.isEmpty) continue;
      images.add(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: AuthedImage(
              url: src,
              token: token,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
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
