import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/memory_service.dart';
import '../shiguang/memory_detail_page.dart';
import '../widgets/states.dart';

/// 年度报告：公私双轴（拾光记忆/对话/情绪 + 公开文章/阅读量 + 念生六态）。
class AnnualReportPage extends StatefulWidget {
  const AnnualReportPage({super.key});

  @override
  State<AnnualReportPage> createState() => _AnnualReportPageState();
}

class _AnnualReportPageState extends State<AnnualReportPage> {
  late final MemoryService _service;
  late int _year;
  AnnualReport? _report;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = MemoryService(context.read<ApiClient>());
    _year = DateTime.now().year;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final report = await _service.annual(_year);
      if (!mounted) return;
      setState(() {
        _report = report;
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

  void _shiftYear(int delta) {
    final next = _year + delta;
    final current = DateTime.now().year;
    if (next > current || next < 2000) return;
    setState(() => _year = next);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    return Scaffold(
      appBar: AppBar(
        title: const Text('年度报告'),
        actions: [
          IconButton(
            tooltip: '上一年',
            icon: const Icon(Icons.chevron_left),
            onPressed: _year <= 2000 ? null : () => _shiftYear(-1),
          ),
          Center(
            child: Text('$_year', style: Theme.of(context).textTheme.titleMedium),
          ),
          IconButton(
            tooltip: '下一年',
            icon: const Icon(Icons.chevron_right),
            onPressed:
                _year >= DateTime.now().year ? null : () => _shiftYear(1),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 760 : double.infinity),
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) {
      return LoadStateView(error: _error, onRetry: _load);
    }
    final report = _report;
    if (report == null || report.memory.total == 0 && report.publicPart.articleCount == 0) {
      return const EmptyState(
        message: '这一年还没有留下记录。\n写下第一句，明年的报告就有了开头。',
        icon: Icons.auto_graph_outlined,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        _YearHeadline(report: report),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            Expanded(
              child: _AxisCard(
                title: '私 · 拾光',
                lines: [
                  '${report.memory.total} 段记忆',
                  '${report.memory.messageCount} 句对话',
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _AxisCard(
                title: '公 · 博客',
                lines: [
                  '${report.publicPart.articleCount} 篇文章',
                  '${report.publicPart.views} 次阅读',
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        _SectionTitle('按月分布'),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: _MonthlyBars(
              months: report.memory.months,
              peakMonth: report.memory.peakMonth,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _SectionTitle('常出现的情绪'),
        if (report.memory.topEmotions.isEmpty)
          Text('这一年还没有提取到情绪。', style: Theme.of(context).textTheme.bodySmall)
        else
          _EmotionBars(emotions: report.memory.topEmotions),
        const SizedBox(height: AppSpacing.lg),
        _SectionTitle('念生 · 想法分布'),
        if (report.ideaStates.isEmpty)
          Text('这一年还没有种下想法。', style: Theme.of(context).textTheme.bodySmall)
        else
          _IdeaDistribution(states: report.ideaStates),
        const SizedBox(height: AppSpacing.lg),
        _SectionTitle('年度代表记忆'),
        if (report.memory.highlights.isEmpty)
          Text('还没有凝聚成日记的记忆。', style: Theme.of(context).textTheme.bodySmall)
        else
          for (final item in report.memory.highlights)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Card(
                child: ListTile(
                  leading: const Icon(
                    Icons.auto_stories_outlined,
                    size: 20,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    item.title?.isNotEmpty == true ? item.title! : '（无标题）',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    [
                      if (item.time != null)
                        '${item.time!.year}-${item.time!.month.toString().padLeft(2, '0')}-${item.time!.day.toString().padLeft(2, '0')}',
                      if ((item.emotions ?? '').isNotEmpty) item.emotions!,
                    ].join(' · '),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MemoryDetailPage(memoryId: item.id),
                    ),
                  ),
                ),
              ),
            ),
        const SizedBox(height: AppSpacing.xxxl),
      ],
    );
  }
}

class _YearHeadline extends StatelessWidget {
  const _YearHeadline({required this.report});

  final AnnualReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${report.year} 年', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: AppSpacing.xs),
        Text(
          report.memory.total == 0
              ? '这一年，博客留下了文字，拾光还没有记录。'
              : '这一年，拾光收下了 ${report.memory.total} 段记忆。',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

class _AxisCard extends StatelessWidget {
  const _AxisCard({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(line, style: Theme.of(context).textTheme.bodyMedium),
              ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyBars extends StatelessWidget {
  const _MonthlyBars({required this.months, this.peakMonth});

  final List<AnnualMonth> months;
  final int? peakMonth;

  @override
  Widget build(BuildContext context) {
    final maxCount = months.fold<int>(1, (best, m) => m.count > best ? m.count : best);
    return Column(
      children: [
        SizedBox(
          height: 120,
          child: CustomPaint(
            size: const Size(double.infinity, 120),
            painter: _MonthlyPainter(
              months: months,
              maxCount: maxCount,
              peakMonth: peakMonth,
              barColor: AppColors.primary,
              baseColor: AppColors.border,
              labelColor: AppColors.textMuted,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('1 月', style: Theme.of(context).textTheme.labelSmall),
            Text('6 月', style: Theme.of(context).textTheme.labelSmall),
            Text('12 月', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ],
    );
  }
}

class _MonthlyPainter extends CustomPainter {
  _MonthlyPainter({
    required this.months,
    required this.maxCount,
    required this.peakMonth,
    required this.barColor,
    required this.baseColor,
    required this.labelColor,
  });

  final List<AnnualMonth> months;
  final int maxCount;
  final int? peakMonth;
  final Color barColor;
  final Color baseColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final baseline = size.height - 18;
    canvas.drawLine(
      Offset(0, baseline),
      Offset(size.width, baseline),
      paint..color = baseColor..strokeWidth = 1,
    );
    if (months.isEmpty) return;
    final slot = size.width / months.length;
    final barWidth = slot * 0.52;
    for (var i = 0; i < months.length; i += 1) {
      final item = months[i];
      final ratio = item.count / maxCount;
      final barHeight = ratio * (baseline - 8);
      final left = slot * i + (slot - barWidth) / 2;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, baseline - barHeight, barWidth, barHeight),
        const Radius.circular(2),
      );
      paint.color = item.month == peakMonth
          ? AppColors.primaryStrong
          : barColor.withValues(alpha: 0.55);
      canvas.drawRRect(rect, paint);
      final text = TextPainter(
        text: TextSpan(
          text: '${item.count}',
          style: TextStyle(fontSize: 9, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(
        canvas,
        Offset(left + (barWidth - text.width) / 2, baseline - barHeight - 12),
      );
    }
  }

  @override
  bool shouldRepaint(_MonthlyPainter oldDelegate) =>
      oldDelegate.months != months || oldDelegate.peakMonth != peakMonth;
}

class _EmotionBars extends StatelessWidget {
  const _EmotionBars({required this.emotions});

  final List<EmotionStat> emotions;

  @override
  Widget build(BuildContext context) {
    final maxCount = emotions.fold<int>(1, (best, e) => e.count > best ? e.count : best);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            for (final emotion in emotions)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    SizedBox(
                      width: 64,
                      child: Text(
                        emotion.emotion,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: emotion.count / maxCount,
                          minHeight: 6,
                          backgroundColor: AppColors.surface,
                          valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${emotion.count}',
                        textAlign: TextAlign.right,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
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

class _IdeaDistribution extends StatelessWidget {
  const _IdeaDistribution({required this.states});

  final List<AnnualIdeaState> states;

  static const _names = {
    'seed': '种子',
    'incubating': '发酵',
    'validating': '验证',
    'acting': '行动',
    'crystallized': '结晶',
    'dormant': '休眠',
  };

  static const _order = [
    'seed',
    'incubating',
    'validating',
    'acting',
    'crystallized',
    'dormant',
  ];

  Color _color(String code) => switch (code) {
        'seed' => AppColors.success,
        'incubating' => AppColors.warning,
        'validating' => AppColors.info,
        'acting' => AppColors.primary,
        'crystallized' => AppColors.primaryStrong,
        _ => AppColors.textMuted,
      };

  @override
  Widget build(BuildContext context) {
    final ordered = [...states]..sort(
        (a, b) => _order.indexOf(a.state).compareTo(_order.indexOf(b.state)),
      );
    final maxCount = ordered.fold<int>(1, (best, s) => s.count > best ? s.count : best);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            for (final state in ordered)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: Text(
                        _names[state.state] ?? state.state,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: state.count / maxCount,
                          minHeight: 6,
                          backgroundColor: AppColors.surface,
                          valueColor: AlwaysStoppedAnimation(_color(state.state)),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      '${state.count}',
                      style: Theme.of(context).textTheme.labelSmall,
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
