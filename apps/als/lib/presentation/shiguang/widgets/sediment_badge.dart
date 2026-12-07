import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// 三级沉淀徽章：三点填充表示 轻沉淀 / 深沉淀 / 时光沉淀。
class SedimentBadge extends StatelessWidget {
  const SedimentBadge({super.key, required this.level, this.showLabel = true});

  /// 1 轻 / 2 深 / 3 时光；0 不渲染。
  final int level;
  final bool showLabel;

  Color get _color => switch (level) {
        3 => AppColors.primaryStrong,
        2 => AppColors.primary,
        _ => AppColors.textMuted,
      };

  String get _label => switch (level) {
        3 => '时光沉淀',
        2 => '深沉淀',
        1 => '轻沉淀',
        _ => '',
      };

  @override
  Widget build(BuildContext context) {
    if (level <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.code),
        color: _color.withValues(alpha: 0.10),
        border: Border.all(color: _color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 3; i += 1)
            Container(
              width: 5,
              height: 5,
              margin: EdgeInsets.only(right: i == 3 ? 0 : 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i <= level ? _color : _color.withValues(alpha: 0.18),
              ),
            ),
          if (showLabel) ...[
            const SizedBox(width: 4),
            Text(
              _label,
              style: TextStyle(fontSize: 11, color: _color, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}
