import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/public_models.dart';
import '../../data/services/public_service.dart';
import '../../state/auth_state.dart';
import 'public_article_detail_page.dart';
import 'widgets/authed_image.dart';
import '../widgets/app_ui.dart';
import '../widgets/paged_list_view.dart';

/// 公开文章列表（只读）。[PublicSquarePage] 把它作为「文章」Tab 内容复用。
class PublicArticlesPage extends StatelessWidget {
  const PublicArticlesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.breakpoint;
    return Scaffold(
      appBar: AppBar(title: const Text('公开文章')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? AppLayout.wide : double.infinity),
          child: const PublicArticlesList(),
        ),
      ),
    );
  }
}

/// 公开广场「文章」Tab 的列表主体（无 Scaffold）。
class PublicArticlesList extends StatelessWidget {
  const PublicArticlesList({super.key});

  @override
  Widget build(BuildContext context) {
    final token = context.read<AuthState>().token;
    final service = PublicArticleService(context.read<ApiClient>());
    return PagedListView<PublicArticle>(
      fetch: (current, size, {bool refresh = false}) =>
          service.page(current: current, size: size, refresh: refresh),
      emptyMessage: '还没有公开文章。',
      emptyHint: '在已凝聚的记忆里点「凝聚并发布」，就能把一段时光发布成公开文章。',
      emptyIcon: Icons.article_outlined,
      itemPadding: EdgeInsets.zero,
      itemBuilder: (context, item, _) => _PublicArticleRow(
        item: item,
        token: token,
        onTap: () => _openDetail(context, item),
      ),
    );
  }

  void _openDetail(BuildContext context, PublicArticle item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicArticleDetailPage(articleId: item.id),
      ),
    );
  }
}

class _PublicArticleRow extends StatelessWidget {
  const _PublicArticleRow({required this.item, required this.token, this.onTap});

  final PublicArticle item;
  final String? token;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final metaStyle = Theme.of(context).textTheme.labelSmall;
    final hasCover = item.coverImage?.isNotEmpty == true;
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: Semantics(
        button: onTap != null,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.button),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.smPlus),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title?.isNotEmpty == true ? item.title! : '（无标题）',
                          style: AppFonts.serif(
                            19,
                            weight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                        if (item.summary?.isNotEmpty == true) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            item.summary!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final c in item.categories.take(1))
                              AppTag(c, color: AppColors.primaryStrong),
                            for (final t in item.tags.take(1))
                              Text(
                                '#$t',
                                style: metaStyle?.copyWith(color: AppColors.info),
                              ),
                            if (item.authorName?.isNotEmpty == true)
                              Text(item.authorName!, style: metaStyle),
                            Text(formatDate(item.createTime), style: metaStyle),
                            Text('${item.views} 阅读', style: metaStyle),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (hasCover) ...[
                    const SizedBox(width: AppSpacing.md),
                    SizedBox(
                      width: 96,
                      height: 72,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.tag),
                        child: AuthedImage(
                          url: item.coverImage!,
                          token: token,
                          fit: BoxFit.cover,
                          cacheWidth: 192,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
