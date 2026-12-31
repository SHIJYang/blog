import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../data/models/idea_models.dart';

/// 念生想法卡片：只保留内容与标签，状态由所在列表达。
class IdeaCard extends StatelessWidget {
  const IdeaCard({super.key, required this.idea, this.onTap, this.dragging = false});

  final Idea idea;
  final VoidCallback? onTap;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final content = idea.content;
    return Material(
      color: dragging ? AppColors.surfaceHover : AppColors.elevated,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.button),
        side: const BorderSide(color: AppColors.borderSubtle),
      ),
      child: Semantics(
        button: onTap != null,
        label: content,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.smPlus,
              vertical: AppSpacing.smPlus,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  content,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (idea.tagList.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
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
      ),
    );
  }
}
