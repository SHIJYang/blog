import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/labels.dart';
import '../../../data/models/memory_models.dart';
import '../../../state/auth_state.dart';
import 'authed_image.dart';
import 'package:provider/provider.dart';

/// 记忆 / 碎念卡片（列表、时光轴、那年今日共用）。
class MemoryCard extends StatelessWidget {
  const MemoryCard({super.key, required this.item, this.onTap});

  final MemoryListItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final hasCover = (item.coverThumb?.isNotEmpty ?? false) || (item.coverPhoto?.isNotEmpty ?? false);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasCover) ...[
                SizedBox(
                  width: 56,
                  height: 56,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.button),
                    child: AuthedImage(
                      url: (item.coverThumb?.isNotEmpty ?? false) ? item.coverThumb! : item.coverPhoto!,
                      token: auth.token,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.autoTitle?.isNotEmpty == true ? item.autoTitle! : '（无标题）',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        _Badge(
                          text: privacyLabel(item.privacy),
                          color: privacyColor(item.privacy),
                          icon: privacyIcon(item.privacy),
                        ),
                      ],
                    ),
                    if (item.diaryPreview?.isNotEmpty == true) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        item.diaryPreview!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Badge(text: kindLabel(item.kind), color: AppColors.textSecondary, icon: kindIcon(item.kind)),
                        _Badge(text: statusLabel(item.status), color: statusColor(item.status)),
                        for (final e in item.emotionList.take(3))
                          _Badge(text: e, color: emotionColor(e)),
                        Text(
                          formatDateTime(item.finishTime ?? item.createTime),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.code),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 3),
          ],
          Text(text, style: TextStyle(fontSize: 11, color: color, height: 1.4)),
        ],
      ),
    );
  }
}
