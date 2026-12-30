import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/idea_models.dart';
import '../../data/services/idea_service.dart';
import 'idea_detail_page.dart';
import 'idea_edit_page.dart';
import 'idea_graph_page.dart';
import 'widgets/idea_card.dart';
import '../widgets/states.dart';

/// 念生：六态看板。
///
/// seed 种子 → incubating 发酵 → validating 验证 → acting 行动 → crystallized 结晶，
/// 外加 dormant 休眠；迁移合法性只信 allowedTargets（状态机表驱动），
/// 非法迁移后端 409 → 卡片回弹并提示。
class NianshengBoardPage extends StatefulWidget {
  const NianshengBoardPage({super.key});

  @override
  State<NianshengBoardPage> createState() => _NianshengBoardPageState();
}

class _NianshengBoardPageState extends State<NianshengBoardPage> {
  late final NianshengState _state;
  String? _mobileState;

  @override
  void initState() {
    super.initState();
    _state = NianshengState(context.read<ApiClient>());
    _state.load();
  }

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  Future<void> _openDetail(Idea idea) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => IdeaDetailPage(ideaId: idea.id, state: _state)),
    );
    _state.load();
  }

  Future<void> _create() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => IdeaEditPage(service: _state.service)),
    );
    _state.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        final wide = MediaQuery.of(context).size.width >= 900;
        return Scaffold(
          appBar: AppBar(
            title: const Text('念生'),
            actions: [
              IconButton(
                tooltip: '关系图谱',
                icon: const Icon(Icons.hub_outlined, size: 22),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => IdeaGraphPage(state: _state),
                  ),
                ),
              ),
              IconButton(
                tooltip: '刷新',
                icon: const Icon(Icons.refresh, size: 22),
                onPressed: () => _state.load(),
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _create,
            icon: const Icon(Icons.add, size: 20),
            label: const Text('种一个想法'),
          ),
          body: _buildBody(wide),
        );
      },
    );
  }

  Widget _buildBody(bool wide) {
    if (_state.loading && _state.columns.isEmpty) {
      return const LoadStateView(loading: true);
    }
    if (_state.error != null && _state.columns.isEmpty) {
      return LoadStateView(error: _state.error, onRetry: () => _state.load());
    }
    if (_state.columns.isEmpty) {
      return const EmptyState(
        message: '还没有想法。',
        icon: Icons.emoji_objects_outlined,
      );
    }

    if (wide) {
      // 桌面：横向六列，列本身不套边框容器
      return SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final column in _state.columns)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.md),
                  child: _BoardColumn(column: column, state: _state, onTapIdea: _openDetail),
                ),
            ],
          ),
        ),
      );
    }
    // 移动：阶段分段切换 + 单列列表
    final columns = _state.columns;
    final selectedCode = columns.any((c) => c.code == _mobileState)
        ? _mobileState!
        : columns.first.code;
    final selected = columns.firstWhere((c) => c.code == selectedCode);
    return Column(
      children: [
        Container(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                for (final column in columns)
                  _StateTab(
                    column: column,
                    selected: column.code == selectedCode,
                    onTap: () => setState(() => _mobileState = column.code),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              96,
            ),
            children: [
              if (selected.ideas.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xxl),
                  child: Center(
                    child: Text(
                      '这个阶段还没有想法。',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                )
              else
                for (final idea in selected.ideas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: IdeaCard(
                      idea: idea,
                      onTap: () => _openDetail(idea),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 移动端阶段分段按钮：选中项下方细金线。
class _StateTab extends StatelessWidget {
  const _StateTab({
    required this.column,
    required this.selected,
    required this.onTap,
  });

  final IdeaColumn column;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${column.name}，${column.count} 个想法',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.smPlus,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: stateColorOf(column.code),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      column.name,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${column.count}',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Container(
                  height: 2,
                  width: 24,
                  color: selected ? AppColors.primary : Colors.transparent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BoardColumn extends StatelessWidget {
  const _BoardColumn({required this.column, required this.state, required this.onTapIdea});

  final IdeaColumn column;
  final NianshengState state;
  final void Function(Idea) onTapIdea;

  @override
  Widget build(BuildContext context) {
    final color = stateColorOf(column.code);
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return DragTarget<Idea>(
      // 只接受状态机允许迁入的想法（红线：客户端不写死迁移边）
      onWillAcceptWithDetails: (details) => details.data.allowedTargets.contains(column.code),
      onAcceptWithDetails: (details) => state.move(details.data, column.code),
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        return Container(
          width: wide ? 300 : double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: highlighted
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  color: AppColors.navActiveBg,
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      column.name,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    Text('${column.count}', style: Theme.of(context).textTheme.labelSmall),
                  ],
                ),
              ),
              const Divider(color: AppColors.borderSubtle, height: 1),
              if (column.ideas.isNotEmpty) const SizedBox(height: AppSpacing.sm),
              if (column.ideas.isEmpty)
                const SizedBox.shrink()
              else
                for (final idea in column.ideas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Draggable<Idea>(
                      data: idea,
                      feedback: Material(
                        color: Colors.transparent,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 280),
                          child: IdeaCard(idea: idea, dragging: true),
                        ),
                      ),
                      childWhenDragging: Opacity(opacity: 0.4, child: IdeaCard(idea: idea)),
                      child: IdeaCard(idea: idea, onTap: () => onTapIdea(idea)),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

/// 想法状态配色（与 linear-style 语义色对齐；后端 color 列为空时的兜底）。
Color stateColorOf(String code) => switch (code) {
      'seed' => AppColors.success, // 种子 = 破土
      'incubating' => AppColors.warning, // 发酵 = 温热
      'validating' => AppColors.info, // 验证 = 冷静
      'acting' => AppColors.primary, // 行动 = 品牌金
      'crystallized' => AppColors.primaryStrong, // 结晶 = 深金
      'dormant' => AppColors.textMuted, // 休眠 = 灰
      _ => AppColors.textSecondary,
    };

/// 念生看板状态。
class NianshengState extends ChangeNotifier {
  NianshengState(this._api) {
    _service = IdeaService(_api);
  }

  final ApiClient _api;
  late final IdeaService _service;

  /// 供编辑页 / 详情页复用同一服务实例。
  IdeaService get service => _service;

  List<IdeaColumn> columns = [];
  bool loading = false;
  String? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      columns = await _service.board();
      error = null;
    } on ApiException catch (e) {
      error = e.message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// 拖拽迁移。非法迁移（409）时提示原因、看板刷新回原状。
  Future<void> move(Idea idea, String toState, {String? reason}) async {
    try {
      await _service.move(idea.id, toState: toState, reason: reason);
    } on ApiException catch (e) {
      // 409：状态机拒绝；400：同状态/空参数
      error = e.message;
    }
    await load();
  }

  /// 新建 / 编辑后刷新。
  Future<void> reload() => load();
}
