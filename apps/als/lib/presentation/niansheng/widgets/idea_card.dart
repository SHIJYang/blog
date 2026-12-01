import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/idea_models.dart';
import '../niansheng_board_page.dart' show stateColorOf;

/// 念生想法卡片。
class IdeaCard extends StatelessWidget {
  const IdeaCard({super.key, required this.idea, this.onTap, this.dragging = false});

  final Idea idea;
  final VoidCallback? onTap;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final color = stateColorOf(idea.state);
    final content = idea.content;
    return Material(
      color: dragging ? AppColors.surfaceHover : AppColors.elevated,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (idea.priority > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.code),
                        color: AppColors.primary.withValues(alpha: 0.15),
                      ),
                      child: Text(
                        'P${idea.priority}',
                        style: const TextStyle(fontSize: 11, color: AppColors.primaryStrong),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  if (idea.fromInsight) ...[
                    const Icon(Icons.auto_awesome, size: 12, color: AppColors.warning),
                    const SizedBox(width: AppSpacing.xs),
                  ],
                  const Spacer(),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                content,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (idea.tagList.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final tag in idea.tagList.take(4))
                      Text(
                        '#$tag',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
