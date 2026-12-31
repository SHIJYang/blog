import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/json.dart';
import 'states.dart';

/// 下拉刷新 + 滚动加载更多的通用分页列表。
///
/// 公开记忆 / 公开文章等只读列表共用，避免每个页面各写一份分页状态机。
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyHint,
    this.emptyIcon = Icons.nights_stay_outlined,
    this.pageSize = 20,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.itemPadding = const EdgeInsets.only(bottom: AppSpacing.md),
  });

  /// 拉取指定页：`(current, size, {refresh}) => page`。
  /// refresh=true 表示下拉刷新 / 重试，调用方应跳过本地缓存强制拉取。
  final Future<PageResult<T>> Function(int current, int size, {bool refresh})
      fetch;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final String emptyMessage;
  final String? emptyHint;
  final IconData emptyIcon;
  final int pageSize;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry itemPadding;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  final _scroll = ScrollController();
  final List<T> _items = [];
  int _current = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;

  @override
  void initState() {
    super.initState();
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

  Future<void> _load({bool refresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.fetch(1, widget.pageSize, refresh: refresh);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.records);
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
      final page = await widget.fetch(_current + 1, widget.pageSize);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.records);
        _current += 1;
        _hasMore = page.hasMore;
      });
    } on ApiException {
      // 下一页失败静默：不打断浏览，滚动到底部可再次触发
    } finally {
      _loadingMore = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) {
      return LoadStateView(error: _error, onRetry: () => _load(refresh: true));
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _load(refresh: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.of(context).size.height * 0.6,
              child: EmptyState(
                message: widget.emptyMessage,
                hint: widget.emptyHint,
                icon: widget.emptyIcon,
              ),
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _load(refresh: true),
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        itemCount: _items.length + (_hasMore ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= _items.length) {
            return const Padding(
              padding: EdgeInsets.all(AppSpacing.lg),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          return Padding(
            padding: widget.itemPadding,
            child: widget.itemBuilder(context, _items[i], i),
          );
        },
      ),
    );
  }
}
