import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/memory_service.dart';
import '../shiguang/memory_detail_page.dart';
import '../widgets/app_ui.dart';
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
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.breakpoint;
    return Scaffold(
      appBar: AppBar(title: const Text('年度报告')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? AppLayout.reading : double.infinity),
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
        message: '这一年没有记录。',
        hint: '在拾光记下几段日常、写几句对话，再回到这里回看这一年。',
        icon: Icons.auto_graph_outlined,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Row(
          children: [
            Expanded(child: _YearHeadline(report: report)),
            IconButton(
              tooltip: '上一年',
              icon: const Icon(Icons.chevron_left, size: 22),
              onPressed: _year <= 2000 ? null : () => _shiftYear(-1),
            ),
            IconButton(
              tooltip: '下一年',
              icon: const Icon(Icons.chevron_right, size: 22),
              onPressed:
                  _year >= DateTime.now().year ? null : () => _shiftYear(1),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        AppGridRow(
          children: [
            AppGridItem(
              span: 5,
              child: _AxisBlock(
                title: '私 · 拾光',
                lines: [
                  '${report.memory.total} 段记忆',
                  '${report.memory.messageCount} 句对话',
                ],
              ),
            ),
            AppGridItem(
              span: 1,
              child: Center(
                child: Container(
                  width: 1,
                  height: 72,
                  color: AppColors.borderSubtle,
                ),
              ),
            ),
            AppGridItem(
              span: 5,
              child: _AxisBlock(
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
        if (report.memory.months.isNotEmpty) ...[
          const AppSectionTitle('按月分布', padding: EdgeInsets.only(bottom: AppSpacing.sm)),
          _MonthlyBars(
            months: report.memory.months,
            peakMonth: report.memory.peakMonth,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (report.memory.topEmotions.isNotEmpty) ...[
          const AppSectionTitle('常出现的情绪', padding: EdgeInsets.only(bottom: AppSpacing.sm)),
          _EmotionBars(emotions: report.memory.topEmotions),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (report.ideaStates.isNotEmpty) ...[
          const AppSectionTitle('念生 · 想法分布', padding: EdgeInsets.only(bottom: AppSpacing.sm)),
          _IdeaDistribution(states: report.ideaStates),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (report.memory.highlights.isNotEmpty) ...[
          const AppSectionTitle('年度代表记忆', padding: EdgeInsets.only(bottom: AppSpacing.xs)),
          for (final item in report.memory.highlights)
            Container(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
              ),
              child: Semantics(
                button: true,
                label: item.title?.isNotEmpty == true ? item.title! : '（无标题）',
                excludeSemantics: true,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => MemoryDetailPage(memoryId: item.id),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.smPlus),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.auto_stories_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: AppSpacing.smPlus),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title?.isNotEmpty == true ? item.title! : '（无标题）',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (item.time != null)
                                      formatDate(item.time),
                                    if ((item.emotions ?? '').isNotEmpty) item.emotions!,
                                  ].join(' · '),
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, size: 18, color: AppColors.textMuted),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.xxl),
      ],
    );
  }
}

class _YearHeadline extends StatelessWidget {
  const _YearHeadline({required this.report});

  final AnnualReport report;

  @override
  Widget build(BuildContext context) {
    return Text(
      '${report.year} 年',
      style: AppFonts.serif(
        34,
        weight: FontWeight.w600,
        color: AppColors.textPrimary,
        height: 1.2,
      ),
    );
  }
}

class _AxisBlock extends StatelessWidget {
  const _AxisBlock({required this.title, required this.lines});

  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppEyebrow(title, color: AppColors.textSecondary),
        const SizedBox(height: AppSpacing.sm),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: Text(
              line,
              style: const TextStyle(
                fontSize: 15,
                height: 1.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
      ],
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
          style: TextStyle(fontSize: 12, color: labelColor),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          for (final emotion in emotions)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(
                      emotion.emotion,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.code),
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
        'seed' => const Color(0xFF8C6D46),
        'incubating' => AppColors.warning,
        'validating' => AppColors.info,
        'acting' => AppColors.success,
        'crystallized' => AppColors.primaryStrong,
        _ => AppColors.textMuted,
      };

  @override
  Widget build(BuildContext context) {
    final ordered = [...states]..sort(
        (a, b) => _order.indexOf(a.state).compareTo(_order.indexOf(b.state)),
      );
    final maxCount = ordered.fold<int>(1, (best, s) => s.count > best ? s.count : best);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          for (final state in ordered)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              child: Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(
                      _names[state.state] ?? state.state,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.code),
                      child: LinearProgressIndicator(
                        value: state.count / maxCount,
                        minHeight: 6,
                        backgroundColor: AppColors.surface,
                        valueColor: AlwaysStoppedAnimation(_color(state.state)),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: 28,
                    child: Text(
                      '${state.count}',
                      textAlign: TextAlign.right,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
