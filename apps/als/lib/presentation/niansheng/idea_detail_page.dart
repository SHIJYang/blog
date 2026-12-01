import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/labels.dart';
import '../../data/models/idea_models.dart';
import '../../data/services/idea_service.dart';
import 'idea_edit_page.dart';
import 'niansheng_board_page.dart' show NianshengState, stateColorOf;

/// 想法详情：内容 / 迁移 / 历史 / AI 分析与质疑。
///
/// - 迁移菜单只列 allowedTargets（状态机表驱动）；
/// - AI 结果结构化四分区展示（claims/assumptions/risks/questions）；
/// - degraded=1 必须可视：提示 + 原始文本，绝不当作失败空白。
class IdeaDetailPage extends StatefulWidget {
  const IdeaDetailPage({super.key, required this.ideaId, required this.state});

  final int ideaId;

  /// 与看板共享的状态（迁移/删除后统一刷新）。
  final NianshengState state;

  @override
  State<IdeaDetailPage> createState() => _IdeaDetailPageState();
}

class _IdeaDetailPageState extends State<IdeaDetailPage> {
  Idea? _idea;
  List<IdeaTransition> _history = [];
  List<IdeaAnalysis> _analyses = [];
  bool _loading = true;
  String? _error;
  bool _aiBusy = false;

  IdeaService get _service => widget.state.service;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final idea = await _service.get(widget.ideaId);
      final history = await _service.history(widget.ideaId);
      final analyses = await _service.analyses(widget.ideaId);
      setState(() {
        _idea = idea;
        _history = history;
        _analyses = analyses;
        _loading = false;
      });
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  String _nameOf(String code) {
    for (final c in widget.state.columns) {
      if (c.code == code) return c.name;
    }
    return code;
  }

  Future<void> _moveTo(String toState) async {
    // 迁移原因可选：先问一次（流水里留下为什么）
    final reason = await _promptReason();
    if (reason == null) return; // 取消
    try {
      await _service.move(widget.ideaId, toState: toState, reason: reason);
      if (mounted) showAppMessage(context, '已迁移');
      await _load();
      await widget.state.load();
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<String?> _promptReason() async {
    final controller = TextEditingController();
    String? result;
    result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('迁移（可选填原因）'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 255,
          decoration: const InputDecoration(hintText: '为什么挪动它？留给以后的自己'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
          ElevatedButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('迁移')),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这个想法？'),
        content: const Text('删除后不可恢复。', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _service.delete(widget.ideaId);
      await widget.state.load();
      if (mounted) {
        showAppMessage(context, '已删除');
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<void> _runAi(String kind) async {
    if (_aiBusy) return;
    setState(() => _aiBusy = true);
    try {
      final analysis = kind == 'analyze'
          ? await _service.analyze(widget.ideaId)
          : await _service.challenge(widget.ideaId);
      setState(() => _analyses.insert(0, analysis));
      if (mounted) {
        showAppMessage(context, analysis.degraded ? 'AI 这次没能好好分析（已留痕）' : (kind == 'analyze' ? '分析完成' : '质疑完成'));
      }
    } on ApiException catch (e) {
      // 429 = AI 限流（10 次/分钟）
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  Future<void> _edit() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => IdeaEditPage(service: _service, idea: _idea)),
    );
    _load();
    widget.state.load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('想法'),
        actions: [
          if (_idea != null) ...[
            IconButton(
              tooltip: '编辑',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: _edit,
            ),
            IconButton(
              tooltip: '删除',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: _delete,
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    if (_error != null || _idea == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error ?? '想法不存在', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(onPressed: _load, child: const Text('重试')),
          ],
        ),
      );
    }
    final idea = _idea!;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            _buildHeader(idea),
            const SizedBox(height: AppSpacing.lg),
            SelectableText(idea.content, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: AppSpacing.lg),
            _buildMoveRow(idea),
            const SizedBox(height: AppSpacing.xl),
            _buildAiSection(),
            const SizedBox(height: AppSpacing.xl),
            _buildHistory(),
            const SizedBox(height: AppSpacing.xxxl),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(Idea idea) {
    final color = stateColorOf(idea.state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.code),
                color: color.withValues(alpha: 0.15),
                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),
              child: Text(
                idea.stateName ?? idea.state,
                style: TextStyle(fontSize: 12, color: color),
              ),
            ),
            if (idea.priority > 0)
              Text('优先级 P${idea.priority}', style: Theme.of(context).textTheme.labelSmall),
            if (idea.fromInsight) ...[
              const Icon(Icons.auto_awesome, size: 12, color: AppColors.warning),
              Text('来自闪光点', style: Theme.of(context).textTheme.labelSmall),
            ],
            Text(formatDateTime(idea.createTime), style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        if (idea.tagList.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final tag in idea.tagList)
                Text('#$tag', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.primaryStrong)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildMoveRow(Idea idea) {
    if (idea.isTerminal && idea.allowedTargets.isEmpty) {
      return Text('「${idea.stateName ?? idea.state}」是终态，不再迁移。', style: Theme.of(context).textTheme.bodySmall);
    }
    if (idea.allowedTargets.isEmpty) {
      return Text('没有可迁入的状态。', style: Theme.of(context).textTheme.bodySmall);
    }
    final names = {for (final c in widget.state.columns) c.code: c.name};
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('迁移到', style: Theme.of(context).textTheme.bodySmall),
        for (final target in idea.allowedTargets)
          OutlinedButton(
            onPressed: () => _moveTo(target),
            child: Text(names[target] ?? target),
          ),
      ],
    );
  }

  Widget _buildAiSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('AI 陪审', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            TextButton.icon(
              onPressed: _aiBusy ? null : () => _runAi('analyze'),
              icon: const Icon(Icons.psychology_outlined, size: 16),
              label: const Text('分析'),
            ),
            TextButton.icon(
              onPressed: _aiBusy ? null : () => _runAi('challenge'),
              icon: const Icon(Icons.gavel_outlined, size: 16),
              label: const Text('质疑'),
            ),
          ],
        ),
        if (_aiBusy)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: AppSpacing.sm),
                Text('正在思考…', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              ],
            ),
          ),
        if (_analyses.isEmpty && !_aiBusy)
          Text(
            '让 AI 把想法摊开看：主张是什么、依赖哪些假设、有什么风险、该问自己什么。\n原始文本永远不会被覆盖。',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          for (final a in _analyses)
            _AnalysisCard(analysis: a),
      ],
    );
  }

  Widget _buildHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('迁移历史', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.md),
        if (_history.isEmpty)
          Text('还在原点，没有迁移记录。', style: Theme.of(context).textTheme.bodySmall)
        else
          for (final t in _history)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: stateColorOf(t.toState), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_nameOf(t.fromState)} → ${_nameOf(t.toState)}　·　${t.trigger ?? 'manual'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (t.reason?.isNotEmpty == true)
                          Text(t.reason!, style: Theme.of(context).textTheme.labelSmall),
                      ],
                    ),
                  ),
                  Text(formatDateTime(t.createTime), style: Theme.of(context).textTheme.labelSmall),
                ],
              ),
            ),
      ],
    );
  }
}

/// 单条 AI 分析结果：结构化四分区 + 降级可视。
class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({required this.analysis});

  final IdeaAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final isChallenge = analysis.kind == 'challenge';
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isChallenge ? Icons.gavel_outlined : Icons.psychology_outlined,
                  size: 14,
                  color: isChallenge ? AppColors.warning : AppColors.primaryStrong,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(isChallenge ? '质疑' : '分析', style: Theme.of(context).textTheme.titleSmall),
                if (analysis.model?.isNotEmpty == true) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Text(analysis.model!, style: Theme.of(context).textTheme.labelSmall),
                ],
                const Spacer(),
                Text(formatDateTime(analysis.createTime), style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            if (analysis.degraded) ...[
              // 红线：degraded=1 必须可视，显示提示 + 原始文本
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.button),
                  color: AppColors.warning.withValues(alpha: 0.1),
                  border: Border.all(color: AppColors.warning.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 14, color: AppColors.warning),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        analysis.degradeMessage ?? 'AI 输出没能解析成结构，原始回答保留在下面。',
                        style: const TextStyle(fontSize: 12, color: AppColors.warning),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (analysis.rawText?.isNotEmpty == true)
                SelectableText(analysis.rawText!, style: Theme.of(context).textTheme.bodySmall),
            ] else ...[
              _Section(title: '主张', items: analysis.section('claims'), color: AppColors.primaryStrong),
              _Section(title: '假设', items: analysis.section('assumptions'), color: AppColors.info),
              _Section(title: '风险', items: analysis.section('risks'), color: AppColors.warning),
              _Section(title: '该问自己的', items: analysis.section('questions'), color: AppColors.success),
            ],
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.items, required this.color});

  final String title;
  final List<String> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
          const SizedBox(height: AppSpacing.xs),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs, left: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('· ', style: TextStyle(color: color)),
                  Expanded(child: SelectableText(item, style: Theme.of(context).textTheme.bodySmall)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
