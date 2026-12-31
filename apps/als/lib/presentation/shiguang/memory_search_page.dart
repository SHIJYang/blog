import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/memory_service.dart';
import '../../state/auth_state.dart';
import '../../state/pin_state.dart';
import '../widgets/app_ui.dart';
import '../widgets/states.dart';
import 'memory_detail_page.dart';
import 'widgets/memory_card.dart';
import 'widgets/pin_gate.dart';

/// 记忆搜索 / 按状态筛选。
///
/// 有关键词走服务端 `search`；无关键词走 `list` 并用 status 过滤。
/// 已废弃（status=4）一律不展示，与时光轴口径一致。
class MemorySearchPage extends StatefulWidget {
  const MemorySearchPage({super.key});

  @override
  State<MemorySearchPage> createState() => _MemorySearchPageState();
}

class _MemorySearchPageState extends State<MemorySearchPage> {
  late final MemoryService _service;
  final _keyword = TextEditingController();
  Timer? _debounce;

  List<MemoryListItem> _items = const [];
  bool _loading = true;
  String? _error;
  int? _status;

  static const _filters = <int?>[null, 1, 2, 3];

  @override
  void initState() {
    super.initState();
    _service = MemoryService(context.read<ApiClient>());
    _fetch();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _keyword.dispose();
    super.dispose();
  }

  void _onKeywordChanged(String _) {
    setState(() {}); // 刷新清空按钮的显隐
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _fetch);
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final keyword = _keyword.text.trim();
    // 已解锁封存时列表/搜索一并带上 X-Sealed-Token，与首页时光轴口径一致
    final pin = context.read<PinState>();
    final sealed = (pin.status?.unlocked ?? false) || (pin.sealedToken?.isNotEmpty ?? false);
    try {
      final page = keyword.isEmpty
          ? await _service.list(current: 1, size: 50, status: _status, sealed: sealed)
          : await _service.search(keyword, current: 1, size: 50, sealed: sealed);
      // 搜索接口不支持 status，关键词模式下在本地按状态过滤
      final items = page.records
          .where((m) => m.status != 4)
          .where((m) => _status == null || m.status == _status)
          .toList();
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _openDetail(MemoryListItem item) async {
    if (item.privacy == 2) {
      final ok = await ensureSealUnlocked(context);
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MemoryDetailPage(memoryId: item.id)),
    );
    if (mounted) _fetch();
  }

  @override
  Widget build(BuildContext context) {
    final token = context.read<AuthState>().token;
    return Scaffold(
      appBar: AppBar(title: const Text('搜索记忆')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppLayout.wide),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: TextField(
                  controller: _keyword,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: _onKeywordChanged,
                  onSubmitted: (_) => _fetch(),
                  decoration: InputDecoration(
                    labelText: '搜索记忆',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    suffixIcon: _keyword.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: '清空',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _keyword.clear();
                              _fetch();
                            },
                          ),
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  children: [
                    for (final status in _filters)
                      AppTabOption(
                        label: status == null ? '全部' : statusLabel(status),
                        selected: _status == status,
                        onTap: () {
                          setState(() => _status = status);
                          _fetch();
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(child: _buildResult(token)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResult(String? token) {
    if (_loading) {
      return const LoadStateView(loading: true);
    }
    if (_error != null) {
      return LoadStateView(error: _error, onRetry: _fetch);
    }
    if (_items.isEmpty) {
      final keyword = _keyword.text.trim();
      return EmptyState(
        message: keyword.isEmpty
            ? '还没有符合条件的记忆。'
            : '没有找到与「$keyword」相关的记忆。',
        hint: keyword.isEmpty
            ? '换个筛选状态试试，或清除条件查看全部记忆。'
            : '试试更短的关键词，或切换上方的状态筛选。',
        icon: Icons.search_off,
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.xxxl,
      ),
      itemCount: _items.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              '共 ${_items.length} 条',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          );
        }
        final item = _items[i - 1];
        return MemoryCard(
          item: item,
          token: token,
          onTap: () => _openDetail(item),
        );
      },
    );
  }
}

