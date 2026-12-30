import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// 列表空态。
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.message, this.icon = Icons.nights_stay_outlined});

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: AppColors.textMuted.withValues(alpha: 0.8)),
            const SizedBox(height: AppSpacing.smPlus),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, height: 1.6, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// 加载 / 错误 + 重试。
class LoadStateView extends StatelessWidget {
  const LoadStateView({super.key, this.loading = false, this.error, this.onRetry, this.empty, this.emptyIcon});

  final bool loading;
  final String? error;
  final VoidCallback? onRetry;

  /// error 为空且 empty 非空时展示空态。
  final String? empty;
  final IconData? emptyIcon;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: Padding(
        padding: EdgeInsets.all(AppSpacing.xl),
        child: CircularProgressIndicator(strokeWidth: 2),
      ));
    }
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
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
                style: const TextStyle(fontSize: 14, height: 1.6, color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.lg),
              OutlinedButton(onPressed: onRetry, child: const Text('重试')),
            ],
          ),
        ),
      );
    }
    if (empty != null) {
      return EmptyState(message: empty!, icon: emptyIcon ?? Icons.nights_stay_outlined);
    }
    return const SizedBox.shrink();
  }
}
