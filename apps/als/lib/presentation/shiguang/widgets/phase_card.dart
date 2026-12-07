import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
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
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: SizedBox(
            height: 64,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        ),
      );
    }
    if (data == null || data.segments.isEmpty) return const SizedBox.shrink();

    final maxCount = data.segments.fold<int>(
      1,
      (best, item) => item.memoryCount > best ? item.memoryCount : best,
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('最近的你', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  data.source == 'ai' ? 'AI 阶段状态' : '按记录归纳',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              data.statement,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    fontSize: 15,
                    height: 1.7,
                  ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final segment in data.segments)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.code),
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
                                    borderRadius: BorderRadius.circular(2),
                                    color: AppColors.primary.withValues(
                                      alpha: segment.memoryCount == 0
                                          ? 0.12
                                          : 0.45,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              segment.start,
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
              ],
            ),
          ],
        ),
      ),
    );
  }
}
