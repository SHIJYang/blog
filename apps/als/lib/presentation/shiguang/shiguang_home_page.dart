import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_compress.dart';
import '../../core/utils/image_pick.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/labels.dart';
import '../../data/models/almanac_models.dart';
import '../../data/models/json.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/almanac_service.dart';
import '../../data/services/memory_service.dart';
import '../../state/auth_state.dart';
import 'memory_detail_page.dart';
import 'memory_search_page.dart';
import 'on_this_day_page.dart';
import 'public_square_page.dart';
import 'emotions_page.dart';
import 'widgets/almanac_card.dart';
import 'widgets/memory_card.dart';
import 'widgets/phase_card.dart';
import 'widgets/pin_gate.dart';
import '../widgets/states.dart';

/// 拾光首页：统计概览 + 碎念快速输入（<3 秒落地）+ 时光轴（按年月分组）。
class ShiguangHomePage extends StatefulWidget {
  const ShiguangHomePage({super.key});

  @override
  State<ShiguangHomePage> createState() => _ShiguangHomePageState();
}

class _ShiguangHomePageState extends State<ShiguangHomePage> {
  late final ShiguangState _state;
  late final AlmanacService _almanacService;

  AlmanacDay? _almanac;
  bool _almanacLoading = false;
  String? _almanacError;

  @override
  void initState() {
    super.initState();
    _state = ShiguangState(context.read<ApiClient>());
    _state.refreshAll();
    _almanacService = AlmanacService();
    _loadAlmanac();
  }

  @override
  void dispose() {
    _almanacService.dispose();
    _state.dispose();
    super.dispose();
  }

  /// 今日历：默认吃当天缓存，force=true 才重新请求（重试按钮）。
  Future<void> _loadAlmanac({bool force = false}) async {
    if (_almanacLoading) return;
    setState(() {
      _almanacLoading = true;
      _almanacError = null;
    });
    try {
      final day = force
          ? await _almanacService.refresh()
          : await _almanacService.today();
      if (!mounted) return;
      setState(() => _almanac = day);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _almanacError = e.message);
    } finally {
      if (mounted) setState(() => _almanacLoading = false);
    }
  }

  /// 照片记忆：选图（手机端可拍照）→ 压缩 → 上传创建 → 直进对话页（对齐 Android MainActivity 流程）。
  Future<void> _pickPhoto() async {
    final picked = await pickUploadImage(context, allowCamera: true);
    if (picked == null || !mounted) return;

    showAppMessage(context, 'AI 正在收纳这一刻…');
    try {
      final raw = await picked.file.readAsBytes();
      final bytes = picked.precompressed ? raw : compressForUpload(raw);
      final note = await _state.createPhoto(bytes, picked.file.name);
      if (!mounted) return;
      showAppMessage(context, '时刻已收纳');
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MemoryDetailPage(memoryId: note.id, freshPhoto: true),
        ),
      );
      _state.refreshAll();
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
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
    // 详情里可能改了隐私/标题/废弃，回来刷新
    _state.refreshAll();
  }

  void _openFeature(String feature) {
    final page = switch (feature) {
      'emotions' => const EmotionsPage(),
      'on-this-day' => const OnThisDayPage(),
      _ => const PublicSquarePage(),
    };
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        final wide = MediaQuery.of(context).size.width >= 900;
        // 顶栏图标在窄屏放不下时，次要入口收进溢出菜单
        final compactBar = MediaQuery.of(context).size.width < 460;
        return Scaffold(
          appBar: AppBar(
            title: const Text('拾光'),
            actions: [
              IconButton(
                tooltip: '搜索记忆',
                icon: const Icon(Icons.search),
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MemorySearchPage()),
                  );
                  if (mounted) _state.refreshAll();
                },
              ),
              if (compactBar)
                PopupMenuButton<String>(
                  tooltip: '更多',
                  icon: const Icon(Icons.more_horiz),
                  onSelected: _openFeature,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'emotions',
                      child: _MenuRow(icon: Icons.mood_outlined, label: '情绪统计'),
                    ),
                    PopupMenuItem(
                      value: 'on-this-day',
                      child: _MenuRow(
                        icon: Icons.calendar_today_outlined,
                        label: '那年今日',
                      ),
                    ),
                    PopupMenuItem(
                      value: 'square',
                      child: _MenuRow(icon: Icons.public_outlined, label: '公开广场'),
                    ),
                  ],
                )
              else ...[
                IconButton(
                  tooltip: '情绪统计',
                  icon: const Icon(Icons.mood_outlined),
                  onPressed: () => _openFeature('emotions'),
                ),
                IconButton(
                  tooltip: '那年今日',
                  icon: const Icon(Icons.calendar_today_outlined),
                  onPressed: () => _openFeature('on-this-day'),
                ),
                IconButton(
                  tooltip: '公开广场',
                  icon: const Icon(Icons.public_outlined),
                  onPressed: () => _openFeature('square'),
                ),
              ],
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              await Future.wait([_state.refreshAll(), _loadAlmanac()]);
            },
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: wide ? 880 : double.infinity,
                ),
                child: _buildBody(),
              ),
            ),
          ),
        );
      },
    );
  }

  /// 阶段卡片：点某一段，列出这段日期内的记忆。
  void _openPhaseSegment(PhaseSegment segment) {
    final start = _parseMonthDay(segment.start);
    if (start == null) return;
    final parsedEnd = _parseMonthDay(segment.end, year: start.year);
    if (parsedEnd == null) return;
    final end = parsedEnd.isBefore(start)
        ? DateTime(parsedEnd.year + 1, parsedEnd.month, parsedEnd.day)
        : parsedEnd;
    final matched = _state.groups
        .expand((group) => group.memories)
        .where((item) {
          final time = item.finishTime ?? item.createTime;
          if (time == null) return false;
          return !time.isBefore(start) &&
              time.isBefore(end.add(const Duration(days: 1)));
        })
        .toList();
    final token = context.read<AuthState>().token;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.dialog)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(sheetContext).size.height * 0.55,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${segment.start} ~ ${segment.end}',
                        style: Theme.of(sheetContext).textTheme.titleMedium,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '${matched.length} 条',
                        style: Theme.of(sheetContext).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: matched.isEmpty
                      ? const EmptyState(
                          message: '这一段没有留下记录。',
                          icon: Icons.nights_stay_outlined,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          itemCount: matched.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) => MemoryCard(
                            item: matched[index],
                            token: token,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => MemoryDetailPage(
                                    memoryId: matched[index].id,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  DateTime? _parseMonthDay(String value, {int? year}) {
    final parts = value.split('-');
    if (parts.length != 2) return null;
    final month = int.tryParse(parts[0]);
    final day = int.tryParse(parts[1]);
    if (month == null || day == null) return null;
    return DateTime(year ?? DateTime.now().year, month, day);
  }

  Widget _buildBody() {
    if (_state.loading && _state.groups.isEmpty) {
      return const _HomeSkeleton();
    }
    if (_state.error != null && _state.groups.isEmpty) {
      return LoadStateView(
        error: _state.error,
        onRetry: () => _state.refreshAll(),
      );
    }
    final token = context.read<AuthState>().token;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            0,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              AlmanacCard(
                loading: _almanacLoading,
                day: _almanac,
                error: _almanacError,
                onRetry: () => _loadAlmanac(force: true),
                stat: _state.stat,
                sealedCount: _state.sealedCount,
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_state.phase != null) ...[
                PhaseCard(
                  phase: _state.phase,
                  loading: _state.phaseLoading,
                  onTapSegment: _openPhaseSegment,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              FragmentComposer(state: _state, onPhoto: _pickPhoto),
              const SizedBox(height: AppSpacing.xl),
            ]),
          ),
        ),
        if (_state.groups.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.only(top: AppSpacing.xxxl),
              child: EmptyState(
                message: '还没有记忆。\n随手写一条碎念，或传一张照片，都是收藏。',
                icon: Icons.nights_stay_outlined,
              ),
            ),
          )
        else ...[
          // 懒构建：列表可能包含上百条记忆，只渲染视口内的卡片
          for (final g in _state.groups) ...[
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              sliver: SliverToBoxAdapter(child: _MonthHeader(group: g)),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              sliver: SliverList.builder(
                itemCount: g.memories.length,
                itemBuilder: (context, i) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: MemoryCard(
                    item: g.memories[i],
                    token: token,
                    onTap: () => _openDetail(g.memories[i]),
                  ),
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xxxl)),
        ],
      ],
    );
  }
}

/// 首屏骨架：数据未到时按真实布局占位，避免整页空转。
class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xxxl,
      ),
      children: [
        Container(
          height: 150,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          height: 92,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        for (var i = 0; i < 4; i++) ...[
          const _SkeletonCard(),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 86,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.elevated,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SkeletonBar(width: 160, height: 14),
                SizedBox(height: AppSpacing.sm),
                _SkeletonBar(width: double.infinity, height: 10),
                SizedBox(height: AppSpacing.xs),
                _SkeletonBar(width: 120, height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.code),
      ),
    );
  }
}

/// 溢出菜单项（图标 + 文字）。
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.primaryStrong),
        const SizedBox(width: AppSpacing.sm),
        Text(label),
      ],
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.group});

  final TimelineGroup group;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            formatMonthGroup(group.year, group.month),
            style: AppFonts.serif(18, weight: FontWeight.w600),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${group.count} 条',
              style: const TextStyle(fontSize: 11, color: AppColors.primaryStrong),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Divider(color: AppColors.borderSubtle, height: 1),
          ),
        ],
      ),
    );
  }
}

/// 首页输入框：写下一句 → 开启与拾光的对话（这句作为对话第一条消息，标题由 AI 写）。
/// 左侧照片按钮 = 照片记忆入口（上传后进入与拾光的对话）。
class FragmentComposer extends StatefulWidget {
  const FragmentComposer({super.key, required this.state, this.onPhoto});

  final ShiguangState state;
  final VoidCallback? onPhoto;

  @override
  State<FragmentComposer> createState() => _FragmentComposerState();
}

class _FragmentComposerState extends State<FragmentComposer> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _sending) return;
    setState(() => _sending = true);
    showAppMessage(context, '正在开启对话…');
    try {
      final note = await widget.state.createText(content);
      if (!mounted) return;
      _controller.clear();
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => MemoryDetailPage(memoryId: note.id, firstMessage: content),
        ),
      );
      // 对话里可能凝聚 / 改了隐私 / 废弃，回来刷新
      if (mounted) widget.state.refreshAll();
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _controller.text.trim().isNotEmpty && !_sending;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        color: AppColors.elevated,
        border: Border.all(
          color: _focus.hasFocus ? AppColors.primary : AppColors.border,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary
                .withValues(alpha: _focus.hasFocus ? 0.12 : 0.04),
            blurRadius: _focus.hasFocus ? 16 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 窄屏（分屏 / 小窗）把操作按钮换行，避免 RenderFlex 溢出
          final compact = constraints.maxWidth < 340;

          final field = CallbackShortcuts(
            bindings: {
              // Enter 发送（Shift+Enter 换行交给默认行为）
              const SingleActivator(LogicalKeyboardKey.enter): _send,
            },
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              minLines: 1,
              maxLines: 5,
              textInputAction: TextInputAction.newline,
              decoration: const InputDecoration(
                hintText: '写一句，开启和拾光的对话…',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
              ),
              onChanged: (_) => setState(() {}),
            ),
          );

          final actions = Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // 照片记忆：选一张，交给拾光，然后聊一聊
              IconButton(
                tooltip: '照片记忆',
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  minimumSize: const Size(38, 38),
                ),
                onPressed: widget.onPhoto,
                icon: const Icon(Icons.add_a_photo_outlined, size: 19),
              ),
              // 公开开关已移除：对话未凝聚时没有正文，公开会投影出空文章；
              // 需要公开时走详情页的「凝聚并发布」或隐私菜单（带二次确认）。
              IconButton(
                tooltip: '开启对话',
                style: IconButton.styleFrom(
                  backgroundColor:
                      canSend ? AppColors.primary : AppColors.surface,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.surface,
                  disabledForegroundColor: AppColors.textMuted,
                  minimumSize: const Size(38, 38),
                ),
                onPressed: canSend ? _send : null,
                icon: _sending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined, size: 19),
              ),
            ],
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 2),
                child: Row(
                  children: [
                    const Icon(
                      Icons.edit_note,
                      size: 14,
                      color: AppColors.primaryStrong,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '随手记一笔',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryStrong,
                        ),
                      ),
                    ),
                    if (!compact)
                      Text(
                        'Enter 开启对话',
                        style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 0.4,
                          color: AppColors.textMuted.withValues(alpha: 0.9),
                        ),
                      ),
                  ],
                ),
              ),
              if (compact) ...[
                field,
                Align(alignment: Alignment.centerRight, child: actions),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(child: field),
                    const SizedBox(width: AppSpacing.xs),
                    actions,
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 拾光首页状态：统计 + 时光轴 + 碎念。
class ShiguangState extends ChangeNotifier {
  ShiguangState(this._api) {
    _service = MemoryService(_api);
  }

  final ApiClient _api;
  late final MemoryService _service;

  MemoryStat? stat;
  List<TimelineGroup> groups = [];
  int? sealedCount;
  PhaseState? phase;
  bool phaseLoading = false;
  bool loading = false;
  String? error;

  Future<void> refreshAll() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      // PIN 状态是辅助信息：查询失败（网络抖动）时退回未解锁，不拖垮整页
      var sealed = false;
      try {
        final pinStatus = await _service.pinStatus(sealed: true);
        sealed = pinStatus.unlocked;
      } on ApiException catch (e) {
        if (e.code == 401) rethrow;
      }
      final statFuture = _service.stat();
      final timelineFuture = _service.timeline(sealed: sealed);
      final listFuture = sealed
          ? _service.list(current: 1, size: 200, sealed: true)
          : Future<PageResult<MemoryListItem>?>.value();
      stat = await statFuture;
      groups = await timelineFuture;
      // 封存数量占位：解锁后从本人列表里数（无专用计数端点，个人规模够用）
      final page = await listFuture;
      sealedCount = page?.records.where((m) => m.privacy == 2).length;
      error = null;
      phaseLoading = true;
      notifyListeners();
      try {
        phase = await _service.phase();
      } on ApiException {
        phase = null; // 阶段状态失败不影响首页主链路
      } finally {
        phaseLoading = false;
      }
    } on ApiException catch (e) {
      error = e.message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// 照片记忆创建（kind=1，status=1 未开始），随后进对话页。
  Future<MemoryNote> createPhoto(Uint8List bytes, String filename) async {
    final note = await _service.createPhoto(bytes, filename);
    await refreshAll();
    return note;
  }

  /// 文字开启对话（kind=2，status=1 未开始，标题由 AI 写），随后进对话页发第一句。
  /// 首页概览刷新不阻塞进入对话页，后台异步刷新即可。
  Future<MemoryNote> createText(String content) async {
    final note = await _service.createText(content);
    unawaited(refreshAll());
    return note;
  }

  /// 碎念落地（kind=2，即成「已成念」，会立即出现在时光轴）。
  Future<void> submitFragment(String content, {required int privacy}) async {
    await _service.fragment(content: content, privacy: privacy);
    await refreshAll();
  }
}
