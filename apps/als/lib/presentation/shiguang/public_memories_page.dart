import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/public_models.dart';
import '../../data/services/public_service.dart';
import '../../state/auth_state.dart';
import 'widgets/authed_image.dart';
import 'public_memory_detail_page.dart';
import '../widgets/states.dart';

/// 公开记忆列表（只读）。[PublicSquarePage] 把它作为「记忆」Tab 内容复用。
class PublicMemoriesPage extends StatelessWidget {
  const PublicMemoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    return Scaffold(
      appBar: AppBar(title: const Text('公开记忆')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 880 : double.infinity),
          child: const PublicMemoriesList(),
        ),
      ),
    );
  }
}

/// 公开广场「记忆」Tab 的列表主体（无 Scaffold）。
class PublicMemoriesList extends StatefulWidget {
  const PublicMemoriesList({super.key});

  @override
  State<PublicMemoriesList> createState() => _PublicMemoriesListState();
}

class _PublicMemoriesListState extends State<PublicMemoriesList> {
  late final PublicMemoryService _service;
  final _scroll = ScrollController();
  List<PublicMemory> _items = [];
  int _current = 1;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = PublicMemoryService(context.read<ApiClient>());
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

  void _openDetail(PublicMemory item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicMemoryDetailPage(memoryId: item.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) return LoadStateView(error: _error, onRetry: _load);
    if (_items.isEmpty) {
      return const EmptyState(
        message: '还没有人把记忆公开在这里。',
        icon: Icons.public_outlined,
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
          child: _PublicMemoryCard(
            item: _items[i],
            onTap: () => _openDetail(_items[i]),
          ),
        );
      },
    );
  }
}

class _PublicMemoryCard extends StatelessWidget {
  const _PublicMemoryCard({required this.item, this.onTap});

  final PublicMemory item;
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
            if (item.coverPhoto?.isNotEmpty == true)
              SizedBox(
                width: double.infinity,
                height: 180,
                child: AuthedImage(
                  url: item.coverPhoto!,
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
                  if (item.diary?.isNotEmpty == true) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      item.diary!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (final e in item.emotionList.take(3))
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.code,
                                  ),
                                  color: emotionColor(e)
                                      .withValues(alpha: 0.12),
                                ),
                                child: Text(
                                  e,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: emotionColor(e),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.person_outline,
                        size: 13,
                        color: AppColors.textMuted,
                      ),
                      Text(
                        (item.authorNickname?.isNotEmpty == true)
                            ? item.authorNickname!
                            : '匿名',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      Text(
                        formatDate(item.finishTime ?? item.createTime),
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
