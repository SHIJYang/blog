import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/labels.dart';
import '../../../data/models/memory_models.dart';
import 'authed_image.dart';

/// 记忆 / 碎念卡片（列表、时光轴、那年今日共用）。
class MemoryCard extends StatelessWidget {
  const MemoryCard({super.key, required this.item, this.token, this.onTap});

  final MemoryListItem item;
  final String? token;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasCover = (item.coverThumb?.isNotEmpty ?? false) || (item.coverPhoto?.isNotEmpty ?? false);
    final title = item.autoTitle?.isNotEmpty == true ? item.autoTitle! : '（无标题）';
    final metaStyle = Theme.of(context).textTheme.labelSmall;

    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: Semantics(
        button: onTap != null,
        label: title,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.button),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.smPlus),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasCover) ...[
                    SizedBox(
                      width: 56,
                      height: 56,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.tag),
                        child: AuthedImage(
                          url: (item.coverThumb?.isNotEmpty ?? false) ? item.coverThumb! : item.coverPhoto!,
                          token: token,
                          fit: BoxFit.cover,
                          cacheWidth: 112,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.smPlus),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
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
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(kindLabel(item.kind), style: metaStyle),
                            Text('·', style: metaStyle),
                            Text(statusLabel(item.status), style: metaStyle),
                            Text('·', style: metaStyle),
                            Text(privacyLabel(item.privacy), style: metaStyle),
                            Text('·', style: metaStyle),
                            Text(
                              formatDateTime(item.finishTime ?? item.createTime),
                              style: metaStyle,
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
        ),
      ),
    );
  }
}
