import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/public_models.dart';
import '../../data/services/public_service.dart';
import '../../state/auth_state.dart';
import '../widgets/states.dart';
import 'widgets/authed_image.dart';
import 'public_article_detail_page.dart';

/// 公开文章列表（只读）。[PublicSquarePage] 把它作为「文章」Tab 内容复用。
class PublicArticlesPage extends StatelessWidget {
  const PublicArticlesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    return Scaffold(
      appBar: AppBar(title: const Text('公开文章')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 880 : double.infinity),
          child: const PublicArticlesList(),
        ),
      ),
    );
  }
}

/// 公开广场「文章」Tab 的列表主体（无 Scaffold）。
class PublicArticlesList extends StatefulWidget {
  const PublicArticlesList({super.key});

  @override
  State<PublicArticlesList> createState() => _PublicArticlesListState();
}

class _PublicArticlesListState extends State<PublicArticlesList> {
  late final PublicArticleService _service;
  final _scroll = ScrollController();
  List<PublicArticle> _items = [];
  int _current = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = PublicArticleService(context.read<ApiClient>());
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
      _loadMore();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await _service.page(current: 1, size: 20);
      if (!mounted) return;
      setState(() {
        _items = page.records;
        _current = 1;
        _hasMore = page.hasMore;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _loading) return;
    _loadingMore = true;
    try {
      final page = await _service.page(current: _current + 1, size: 20);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.records);
        _current += 1;
        _hasMore = page.hasMore;
      });
    } on ApiException {
      // 静默：下一屏加载失败不打断浏览
    } finally {
      _loadingMore = false;
    }
  }

  void _openDetail(PublicArticle item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicArticleDetailPage(articleId: item.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) return LoadStateView(error: _error, onRetry: _load);
    if (_items.isEmpty) {
      return const EmptyState(
        message: '还没有公开文章。',
        icon: Icons.article_outlined,
      );
    }
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: _items.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i >= _items.length) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: _PublicArticleCard(
            item: _items[i],
            onTap: () => _openDetail(_items[i]),
          ),
        );
      },
    );
  }
}

class _PublicArticleCard extends StatelessWidget {
  const _PublicArticleCard({required this.item, this.onTap});

  final PublicArticle item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.coverImage?.isNotEmpty == true)
              SizedBox(
                width: double.infinity,
                height: 160,
                child: AuthedImage(
                  url: item.coverImage!,
                  token: auth.token,
                  fit: BoxFit.cover,
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title?.isNotEmpty == true ? item.title! : '（无标题）',
                    style: Theme.of(context).textTheme.titleMedium,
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
                      for (final c in item.categories)
                        _Tag(text: c, color: AppColors.primaryStrong),
                      for (final t in item.tags.take(2))
                        _Tag(text: '#$t', color: AppColors.info),
                      if (item.authorName?.isNotEmpty == true)
                        Text(
                          item.authorName!,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      Text(
                        formatDate(item.createTime),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      Text(
                        '${item.views} 阅读',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.code),
        color: color.withValues(alpha: 0.10),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: color)),
    );
  }
}
