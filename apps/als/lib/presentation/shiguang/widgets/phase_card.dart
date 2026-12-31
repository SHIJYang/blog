import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/labels.dart';
import '../../../data/models/memory_models.dart';

/// 首页「阶段性状态」卡片：一句 AI 阶段描述 + 4 段时间的情绪密度。
class PhaseCard extends StatelessWidget {
  const PhaseCard({
    super.key,
    this.phase,
    this.loading = false,
    this.onTapSegment,
  });

  final PhaseState? phase;
  final bool loading;
  final ValueChanged<PhaseSegment>? onTapSegment;

  @override
  Widget build(BuildContext context) {
    final data = phase;
    if (loading && data == null) {
      return const SizedBox(
        height: 64,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (data == null || data.segments.isEmpty) return const SizedBox.shrink();

    final maxCount = data.segments.fold<int>(
      1,
      (best, item) => item.memoryCount > best ? item.memoryCount : best,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '最近的你',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            data.statement,
            style: AppFonts.serif(
              19,
              color: AppColors.textPrimary,
              height: 1.65,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final segment in data.segments)
                Expanded(
                  child: Semantics(
                    button: onTapSegment != null,
                    label:
                        '${formatMonthDayCode(segment.start)} 至 ${formatMonthDayCode(segment.end)}，${segment.memoryCount} 条记忆',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.button),
                      onTap: onTapSegment == null
                          ? null
                          : () => onTapSegment!(segment),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 2,
                          vertical: AppSpacing.xs,
                        ),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 34,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  width: 10,
                                  height:
                                      6 + 26 * (segment.memoryCount / maxCount),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(AppRadius.code),
                                    color: AppColors.primary.withValues(
                                      alpha: segment.memoryCount == 0
                                          ? 0.14
                                          : 0.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              formatMonthDayCode(segment.start),
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            Text(
                              segment.memoryCount == 0
                                  ? '·'
                                  : '${segment.memoryCount} 条',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
