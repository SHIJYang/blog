import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

/// 隐私 / 状态 / 类型 / 情绪的中文标签与配色（与 Web 管理端口径一致）。

// privacy：0 公开 / 1 私密 / 2 封存
String privacyLabel(int privacy) => switch (privacy) {
      0 => '公开',
      2 => '封存',
      _ => '私密',
    };

Color privacyColor(int privacy) => switch (privacy) {
      // 绿色只留给真实在线 / 进行中；公开态用品牌金表达。
      0 => AppColors.primary,
      2 => AppColors.info,
      _ => AppColors.textSecondary,
    };

IconData privacyIcon(int privacy) => switch (privacy) {
      0 => Icons.public_outlined,
      2 => Icons.lock_outline,
      _ => Icons.lock_open_outlined,
    };

// status：1 未开始 / 2 对话中 / 3 已成念 / 4 已废弃
String statusLabel(int status) => switch (status) {
      2 => '对话中',
      3 => '已成念',
      4 => '已废弃',
      _ => '未开始',
    };

Color statusColor(int status) => switch (status) {
      2 => AppColors.success, // 对话中 = 进行中
      3 => AppColors.primaryStrong,
      4 => AppColors.textMuted,
      _ => AppColors.info,
    };

// kind：1 照片记忆 / 2 纯文本碎念 / 3 心境随笔
String kindLabel(int kind) => switch (kind) {
      2 => '碎念',
      3 => '随笔',
      _ => '照片记忆',
    };

IconData kindIcon(int kind) => switch (kind) {
      2 => Icons.chat_bubble_outline,
      3 => Icons.edit_note_outlined,
      _ => Icons.photo_outlined,
    };

/// 情绪 → 颜色（七类情绪 + 兜底按名字散列）。
Color emotionColor(String emotion) {
  // 浅色纸金语境下的情绪色（保证 3:1 以上对比度）
  const map = <String, Color>{
    '开心': Color(0xFF9A5B08), // 琥珀
    '松弛': Color(0xFF7A5C8E), // 紫藤
    '治愈': Color(0xFF0F6F66), // 青碧
    '充实': Color(0xFF8A6109), // 品牌金
    '平淡': Color(0xFF706A5E), // 暖灰
    '疲惫': Color(0xFF5F5A50), // 深灰
    '想念': Color(0xFFA23E60), // 豆沙红
  };
  if (map.containsKey(emotion)) return map[emotion]!;
  // 兜底：稳定散列到一组 AA 对比度颜色
  const fallback = [
    Color(0xFF8A6109),
    Color(0xFF0F6F66),
    Color(0xFFA23E60),
    Color(0xFF7A5C8E),
    Color(0xFF9A5B08),
  ];
  return fallback[emotion.hashCode.abs() % fallback.length];
}

/// 日期格式化（后端 ISO-8601，无时区）。
String formatDate(DateTime? t) =>
    t == null ? '' : DateFormat('yyyy年M月d日').format(t);

String formatDateTime(DateTime? t) =>
    t == null ? '' : DateFormat('yyyy年M月d日 HH:mm').format(t);

String formatMonthGroup(int year, int month) => '$year年$month月';

String formatShort(DateTime? t) => t == null ? '' : DateFormat('M月d日 HH:mm').format(t);

/// 带星期的完整日期（如 2025年10月1日 · 星期三）。
String formatWeekdayDate(DateTime t) {
  const weekdays = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日'];
  return '${formatDate(t)} · ${weekdays[t.weekday - 1]}';
}

/// 将后端 `MM-DD`（或 `M-D`）转成统一的 `M月d日`；不是该格式时原样返回。
String formatMonthDayCode(String code) {
  final parts = code.trim().split('-');
  if (parts.length != 2) return code;
  final month = int.tryParse(parts[0]);
  final day = int.tryParse(parts[1]);
  if (month == null || day == null) return code;
  return '$month月$day日';
}
