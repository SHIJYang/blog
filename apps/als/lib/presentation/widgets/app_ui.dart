import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// 共享界面原语：分组列表、列表行、标签与分区标题。
///
/// 设计口径：纸页编辑感，尽量用留白、细分隔线与对齐表达层级，
/// 避免一张页面里层层叠卡片。组内间距小于组间间距。

/// 小标签：圆角 6，浅色底由文字色推导，单卡最多 2 个。
class AppTag extends StatelessWidget {
  const AppTag(
    this.label, {
    super.key,
    this.color = AppColors.textSecondary,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.tag),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: AppSpacing.xs),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              fontWeight: FontWeight.w400,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// 统一筛选 / 分段标签：无边框，选中靠字重 + 2px 金色下划线表达。
/// 搜索筛选与念生移动端阶段切换复用同一控件。
class AppTabOption extends StatelessWidget {
  const AppTabOption({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
    this.trailing,
    this.semanticLabel,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;
  final String? trailing;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.button),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.smPlus),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      Text(
                        trailing!,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Container(
                  height: 2,
                  width: 24,
                  color: selected ? AppColors.primary : Colors.transparent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 分区眉题（等宽小字，弱化但可读）。
class AppEyebrow extends StatelessWidget {
  const AppEyebrow(this.text, {super.key, this.color = AppColors.textMuted});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppFonts.mono(size: 12, color: color, letterSpacing: 1.4),
    );
  }
}

/// 分区标题（15 / w600），右侧可带计数或操作。
class AppSectionTitle extends StatelessWidget {
  const AppSectionTitle(
    this.title, {
    super.key,
    this.count,
    this.trailing,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final String? count;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Text(
              count!,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// 单层分组容器：白底 + 细边 + 圆角 12，内部以分隔线区分行。
class AppListGroup extends StatelessWidget {
  const AppListGroup({
    super.key,
    required this.children,
    this.dividerIndent = AppSpacing.md,
    this.dividerEndIndent = AppSpacing.md,
  });

  final List<Widget> children;
  final double dividerIndent;
  final double dividerEndIndent;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      rows.add(children[i]);
      if (i != children.length - 1) {
        rows.add(
          Divider(
            height: 1,
            thickness: 1,
            indent: dividerIndent,
            endIndent: dividerEndIndent,
            color: AppColors.borderSubtle,
          ),
        );
      }
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.elevated,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: rows,
      ),
    );
  }
}

/// 分组列表行：图标 20 + 标题 15 + 可选副标题 12 + 尾部组件。
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.showChevron = true,
    this.minHeight = 52,
  });

  final IconData? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;
  final bool showChevron;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final foreground = danger ? AppColors.error : AppColors.textPrimary;
    final secondary = danger ? AppColors.error : AppColors.textMuted;
    final content = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.smPlus,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              Icon(leading, size: 18, color: danger ? AppColors.error : AppColors.textSecondary),
              const SizedBox(width: AppSpacing.smPlus),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                      color: foreground,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: secondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              trailing!,
            ] else if (onTap != null && showChevron) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: danger ? AppColors.error.withValues(alpha: 0.7) : AppColors.textMuted,
              ),
            ],
          ],
        ),
      ),
    );

    return Semantics(
      button: onTap != null,
      label: subtitle == null ? title : '$title，$subtitle',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: content,
        ),
      ),
    );
  }
}

/// 页面底部留白（滚动内容不被手势条遮挡）。
class AppBottomSpacer extends StatelessWidget {
  const AppBottomSpacer({super.key, this.height = AppSpacing.xxl});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}
