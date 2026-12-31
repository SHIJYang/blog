import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// 列表空态：一句状态 + 一句产品用法（下一步做什么），不编造示例数据。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.message,
    this.hint,
    this.action,
    this.icon = Icons.nights_stay_outlined,
  });

  final String message;

  /// 产品用法引导：告诉用户下一步可以做什么。
  final String? hint;

  /// 可选下一步操作。
  final Widget? action;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: AppColors.textMuted.withValues(alpha: 0.8)),
            const SizedBox(height: AppSpacing.smPlus),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ) ??
                  const TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: AppColors.textSecondary,
                  ),
            ),
            if (hint != null && hint!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                width: 360,
                child: Text(
                  hint!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.md),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// 加载 / 错误 + 重试。
class LoadStateView extends StatelessWidget {
  const LoadStateView({
    super.key,
    this.loading = false,
    this.error,
    this.onRetry,
    this.empty,
    this.emptyIcon,
    this.emptyHint,
    this.emptyAction,
  });

  final bool loading;
  final String? error;
  final VoidCallback? onRetry;

  /// error 为空且 empty 非空时展示空态。
  final String? empty;
  final IconData? emptyIcon;
  final String? emptyHint;
  final Widget? emptyAction;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xl),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 28,
                color: AppColors.textMuted.withValues(alpha: 0.8),
              ),
              const SizedBox(height: AppSpacing.smPlus),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ) ??
                    const TextStyle(
                      fontSize: 15,
                      height: 1.6,
                      color: AppColors.textSecondary,
                    ),
              ),
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }
    if (empty != null) {
      return EmptyState(
        message: empty!,
        hint: emptyHint,
        action: emptyAction,
        icon: emptyIcon ?? Icons.nights_stay_outlined,
      );
    }
    return const SizedBox.shrink();
  }
}
