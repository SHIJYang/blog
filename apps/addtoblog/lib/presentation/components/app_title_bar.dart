import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// 自绘标题栏：左侧可拖动，右侧是账号区与置顶 / 最小化 / 收起按钮。
///
/// 原生标题栏在 [AppWindow.configure] 里被隐藏，所以拖动必须由这里发起。
class AppTitleBar extends StatelessWidget {
  const AppTitleBar({
    super.key,
    required this.title,
    required this.pinned,
    required this.onDragStart,
    required this.onTogglePin,
    required this.onMinimize,
    required this.onClose,
    this.account,
  });

  final String title;
  final Widget? account;
  final bool pinned;
  final VoidCallback onDragStart;
  final VoidCallback onTogglePin;
  final VoidCallback onMinimize;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => onDragStart(),
              child: MouseRegion(
                cursor: SystemMouseCursors.basic,
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.lg,
                    right: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          ?account,
          _BarButton(
            icon: pinned ? Icons.push_pin : Icons.push_pin_outlined,
            tooltip: pinned ? '取消置顶' : '窗口置顶',
            selected: pinned,
            onTap: onTogglePin,
          ),
          _BarButton(
            icon: Icons.remove,
            tooltip: '最小化',
            onTap: onMinimize,
          ),
          _BarButton(
            icon: Icons.close,
            tooltip: '收起到托盘',
            onTap: onClose,
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, size: 15),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 30, height: 28),
      style: IconButton.styleFrom(
        foregroundColor: selected ? scheme.primary : scheme.onSurfaceVariant,
        highlightColor: scheme.primary.withValues(alpha: 0.08),
      ),
    );
  }
}
