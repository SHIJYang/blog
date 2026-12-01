import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/almanac_models.dart';
import '../../../data/models/memory_models.dart';

/// 今日历卡片（万年历）：公历 / 农历 / 干支 / 宜忌 / 节日 / 节气 + 记忆统计。
///
/// 纯展示组件：数据、加载态与重试回调都由拾光首页注入。
class AlmanacCard extends StatelessWidget {
  const AlmanacCard({
    super.key,
    required this.loading,
    this.day,
    this.error,
    this.onRetry,
    this.stat,
    this.sealedCount,
  });

  final bool loading;
  final AlmanacDay? day;
  final String? error;
  final VoidCallback? onRetry;
  final MemoryStat? stat;
  final int? sealedCount;

  static const _weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

  @override
  Widget build(BuildContext context) {
    final data = day;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFDFBF4), AppColors.elevated],
        ),
      ),
      child: data != null
          ? _buildData(data)
          : loading
              ? const _AlmanacSkeleton()
              : _buildFallback(context),
    );
  }

  Widget _buildData(AlmanacDay data) {
    final ganZhi = [data.ganZhiYear, data.ganZhiMonth, data.ganZhiDay]
        .where((e) => e.isNotEmpty)
        .join(' · ');
    final meta = [
      if (data.zodiac.isNotEmpty) '生肖${data.zodiac}',
      if (data.constellation.isNotEmpty) data.constellation,
      if (data.dayWuXing.isNotEmpty) data.dayWuXing,
      if (data.xiu.isNotEmpty) data.xiu,
      if (data.liuYao.isNotEmpty) '六曜${data.liuYao}',
      if (data.chongSha.isNotEmpty) data.chongSha,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '今日历',
              style: AppFonts.mono(
                size: 10.5,
                color: AppColors.primaryStrong,
                letterSpacing: 1.6,
              ),
            ),
            const Spacer(),
            if (data.jieQi.isNotEmpty)
              data.jieQiMessage.isEmpty
                  ? _Tag(text: '节气 · ${data.jieQi}', color: AppColors.primary)
                  : Tooltip(
                      message: data.jieQiMessage,
                      child: _Tag(
                        text: '节气 · ${data.jieQi}',
                        color: AppColors.primary,
                      ),
                    ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          _solarLine(data),
          style: AppFonts.mono(
            size: 11,
            color: AppColors.textMuted,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${data.lunarMonth}${data.lunarDay}',
          style: AppFonts.serif(26, weight: FontWeight.w600, height: 1.25),
        ),
        if (ganZhi.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            ganZhi,
            style: AppFonts.mono(size: 11, color: AppColors.textSecondary),
          ),
        ],
        if (data.festivals.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final festival in data.festivals)
                _Tag(text: festival, color: AppColors.primaryStrong),
            ],
          ),
        ],
        const Padding(
          padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Divider(color: AppColors.borderSubtle, height: 1),
        ),
        _YiJiRow(label: '宜', items: data.yi, color: AppColors.success),
        const SizedBox(height: AppSpacing.xs),
        _YiJiRow(label: '忌', items: data.ji, color: AppColors.error),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            meta.join(' · '),
            style: AppFonts.mono(size: 10.5, color: AppColors.textMuted),
          ),
        ],
        if (stat != null) ...[
          const SizedBox(height: AppSpacing.xs),
          _StatLine(stat: stat!, sealedCount: sealedCount),
        ],
      ],
    );
  }

  Widget _buildFallback(BuildContext context) {
    final now = DateTime.now();
    final solar = '${now.year}.${_pad(now.month)}.${_pad(now.day)}'
        ' · ${_weekdays[now.weekday - 1]}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                solar,
                style: AppFonts.mono(
                  size: 11,
                  color: AppColors.textMuted,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '农历信息暂时未取到',
                style: AppFonts.serif(20, weight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                error ?? '稍后可以再试一次',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (onRetry != null)
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('重试'),
          ),
      ],
    );
  }

  static String _solarLine(AlmanacDay data) {
    if (data.year.isNotEmpty && data.month.isNotEmpty && data.day.isNotEmpty) {
      final date = '${data.year}.${_pad(data.month)}.${_pad(data.day)}';
      return data.weekday.isEmpty ? date : '$date · ${data.weekday}';
    }
    final now = DateTime.now();
    return '${now.year}.${_pad(now.month)}.${_pad(now.day)}'
        ' · ${_weekdays[now.weekday - 1]}';
  }

  static String _pad(Object? value) =>
      value.toString().padLeft(2, '0');
}

/// 宜 / 忌 一行：标签 + 事务列表。
class _YiJiRow extends StatelessWidget {
  const _YiJiRow({required this.label, required this.items, required this.color});

  final String label;
  final List<String> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(AppRadius.code),
            border: Border.all(color: color.withValues(alpha: 0.28)),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
              height: 1.2,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            items.isEmpty ? '—' : items.join(' · '),
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.6,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

/// 记忆统计：连续天数 / 总条数 / 对话中 / 已封存。
class _StatLine extends StatelessWidget {
  const _StatLine({required this.stat, this.sealedCount});

  final MemoryStat stat;
  final int? sealedCount;

  @override
  Widget build(BuildContext context) {
    final sealed = sealedCount ?? 0;
    final parts = <String>[
      '连续 ${stat.continueDays} 天',
      '共 ${stat.totalMemory} 条',
      if (stat.chattingCount > 0) '${stat.chattingCount} 条对话中',
      if (sealed > 0) '$sealed 条已封存',
    ];
    return Row(
      children: [
        const Icon(
          Icons.local_fire_department_outlined,
          size: 13,
          color: AppColors.primary,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            parts.join(' · '),
            style: AppFonts.mono(size: 10.5, color: AppColors.textMuted),
          ),
        ),
      ],
    );
  }
}

/// 小标签（节气 / 节日）。
class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.code),
        border: Border.all(color: color.withValues(alpha: 0.26)),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: color, height: 1.4)),
    );
  }
}

/// 首屏占位：与真实卡片同构，避免加载时页面跳动。
class _AlmanacSkeleton extends StatelessWidget {
  const _AlmanacSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        _SkeletonBar(width: 64, height: 10),
        SizedBox(height: AppSpacing.sm),
        _SkeletonBar(width: 132, height: 10),
        SizedBox(height: AppSpacing.xs),
        _SkeletonBar(width: 96, height: 24),
        SizedBox(height: AppSpacing.sm),
        _SkeletonBar(width: double.infinity, height: 10),
        SizedBox(height: AppSpacing.xs),
        _SkeletonBar(width: 220, height: 10),
      ],
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.code),
      ),
    );
  }
}
