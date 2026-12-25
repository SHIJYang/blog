import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 本地 JSON 缓存（SharedPreferences）。
///
/// 只缓存「可重建、不涉及封存敏感内容」的读接口结果：
/// - `u.<username>.*`：某登录用户的私有缓存（个人资料 / 年度报告 / 情绪统计 / 阶段状态等），
///   登出时整体清空，避免换账号串数据；
/// - `a.*`：匿名公开读缓存（公开广场的记忆 / 文章列表与详情）。
///
/// 读写失败一律静默降级为「未命中」，不影响主流程。
class LocalCache {
  LocalCache._();

  static const _prefix = 'als.cache.';

  /// 读取缓存；[ttl] 为 null 表示不过期。
  /// 命中返回解析后的 `data`，未命中 / 过期 / 损坏返回 null。
  static Future<dynamic> read(String key, {Duration? ttl}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefix$key');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (ttl != null) {
        final at = (decoded['at'] as num?)?.toInt() ?? 0;
        final age = DateTime.now().millisecondsSinceEpoch - at;
        if (age < 0 || age > ttl.inMilliseconds) return null;
      }
      return decoded['data'];
    } catch (_) {
      return null;
    }
  }

  /// 写入缓存；[data] 会被 JSON 编码。失败静默忽略。
  static Future<void> write(String key, Object? data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_prefix$key',
        jsonEncode({
          'at': DateTime.now().millisecondsSinceEpoch,
          'data': data,
        }),
      );
    } catch (_) {
      // 缓存写入失败不影响主流程
    }
  }

  /// 删除单个缓存键。
  static Future<void> remove(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefix$key');
    } catch (_) {
      // 忽略
    }
  }

  /// 清空指定作用域前缀下的全部缓存，例如 `u.sjy.`、`a.`。
  static Future<void> clearPrefix(String scopePrefix) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final full = '$_prefix$scopePrefix';
      final keys = prefs.getKeys().where((key) => key.startsWith(full)).toList();
      for (final key in keys) {
        await prefs.remove(key);
      }
    } catch (_) {
      // 忽略
    }
  }
}
