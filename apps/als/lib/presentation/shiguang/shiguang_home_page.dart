import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/image_compress.dart';
import '../../core/utils/image_pick.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/labels.dart';
import '../../data/models/json.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/memory_service.dart';
import 'memory_detail_page.dart';
import 'on_this_day_page.dart';
import 'public_square_page.dart';
import 'emotions_page.dart';
import 'widgets/memory_card.dart';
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

  @override
  void initState() {
    super.initState();
    _state = ShiguangState(context.read<ApiClient>());
    _state.refreshAll();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        final wide = MediaQuery.of(context).size.width >= 900;
        return Scaffold(
          appBar: AppBar(
            title: const Text('拾光'),
            actions: [
              IconButton(
                tooltip: '情绪统计',
                icon: const Icon(Icons.mood_outlined),
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const EmotionsPage())),
              ),
              IconButton(
                tooltip: '那年今日',
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const OnThisDayPage()),
                ),
              ),
              IconButton(
                tooltip: '公开广场',
                icon: const Icon(Icons.public_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PublicSquarePage()),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => _state.refreshAll(),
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

  Widget _buildBody() {
    if (_state.loading && _state.groups.isEmpty) {
      return const LoadStateView(loading: true);
    }
    if (_state.error != null && _state.groups.isEmpty) {
      return LoadStateView(
        error: _state.error,
        onRetry: () => _state.refreshAll(),
      );
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      children: [
        _StatHeader(stat: _state.stat, sealedCount: _state.sealedCount),
        const SizedBox(height: AppSpacing.md),
        FragmentComposer(state: _state, onPhoto: _pickPhoto),
        const SizedBox(height: AppSpacing.xl),
        if (_state.groups.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.xxxl),
            child: EmptyState(
              message: '还没有记忆。\n随手写一条碎念，或传一张照片，都是收藏。',
              icon: Icons.nights_stay_outlined,
            ),
          )
        else
          for (final g in _state.groups) ...[
            _MonthHeader(group: g),
            for (final item in g.memories)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: MemoryCard(item: item, onTap: () => _openDetail(item)),
              ),
            const SizedBox(height: AppSpacing.md),
          ],
        const SizedBox(height: AppSpacing.xxxl),
      ],
    );
  }
}

class _StatHeader extends StatelessWidget {
  const _StatHeader({required this.stat, required this.sealedCount});

  final MemoryStat? stat;
  final int? sealedCount;

  @override
  Widget build(BuildContext context) {
    final s = stat;
    if (s == null) return const SizedBox.shrink();
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        _StatChip(
          icon: Icons.local_fire_department_outlined,
          label: '连续 ${s.continueDays} 天',
        ),
        _StatChip(
          icon: Icons.auto_stories_outlined,
          label: '共 ${s.totalMemory} 条',
        ),
        if (s.chattingCount > 0)
          _StatChip(
            icon: Icons.forum_outlined,
            label: '${s.chattingCount} 条对话中',
          ),
        if (sealedCount != null && sealedCount! > 0)
          _StatChip(icon: Icons.lock_outline, label: '$sealedCount 条已封存'),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.button),
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppColors.primaryStrong),
          const SizedBox(width: AppSpacing.xs),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.group});

  final TimelineGroup group;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 16,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: AppColors.brandButton,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            formatMonthGroup(group.year, group.month),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            '${group.count} 条',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

/// 碎念快速输入：一次输入即「已成念」，回车或点发送直接落地。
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
  bool _public = false;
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
    try {
      await widget.state.submitFragment(content, privacy: _public ? 0 : 1);
      _controller.clear();
      _focus.requestFocus();
      if (mounted) {
        showAppMessage(context, _public ? '已落地，并同步发布到博客公开列表' : '已轻轻放下');
      }
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        color: AppColors.elevated,
        border: Border.all(
          color: _focus.hasFocus ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: CallbackShortcuts(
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
                  hintText: '记一点什么…（Enter 直接落地）',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          // 照片记忆：选一张，交给拾光，然后聊一聊
          IconButton(
            tooltip: '照片记忆',
            onPressed: widget.onPhoto,
            icon: const Icon(Icons.add_a_photo_outlined, size: 20),
          ),
          const SizedBox(width: AppSpacing.sm),
          // 公开开关：默认私密；公开会立即投影到博客
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.code),
            onTap: () => setState(() => _public = !_public),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _public ? Icons.public_outlined : Icons.lock_open_outlined,
                    size: 16,
                    color: _public ? AppColors.success : AppColors.textMuted,
                  ),
                  Text(
                    _public ? '公开' : '私密',
                    style: TextStyle(
                      fontSize: 12,
                      color: _public ? AppColors.success : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          IconButton(
            tooltip: '落地',
            onPressed: _controller.text.trim().isEmpty || _sending
                ? null
                : _send,
            icon: _sending
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.send_outlined,
                    size: 20,
                    color: AppColors.primaryStrong,
                  ),
          ),
        ],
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
  bool loading = false;
  String? error;

  Future<void> refreshAll() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final pinStatus = await _service.pinStatus(sealed: true);
      final sealed = pinStatus.unlocked;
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

  /// 碎念落地（kind=2，即成「已成念」，会立即出现在时光轴）。
  Future<void> submitFragment(String content, {required int privacy}) async {
    await _service.fragment(content: content, privacy: privacy);
    await refreshAll();
  }
}
