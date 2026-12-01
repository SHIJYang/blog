import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../models/almanac_models.dart';

/// 万年历接口客户端。
///
/// 数据按自然日变化，因此把响应缓存到 shared_preferences：
/// 冷启动直接读当天缓存，只有缓存缺失或用户手动重试才发请求，
/// 避免公共 ID/KEY 的每分钟频次限制把卡片打成错误态。
class AlmanacService {
  AlmanacService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _cachePrefix = 'als.almanac.';

  /// 当天数据：命中缓存直接返回，否则请求并写入缓存。
  Future<AlmanacDay> today() async {
    final cached = await _readCache();
    if (cached != null) return cached;
    return refresh();
  }

  /// 忽略缓存重新请求（用户点「重试」时用）。
  Future<AlmanacDay> refresh() async {
    final json = await _request();
    await _writeCache(json);
    return AlmanacDay.fromJson(json);
  }

  void dispose() => _client.close();

  Future<Map<String, dynamic>> _request() async {
    final uri = Uri.parse(AppConfig.almanacEndpoint).replace(
      queryParameters: {
        'id': AppConfig.almanacApiId,
        'key': AppConfig.almanacApiKey,
      },
    );

    http.Response response;
    try {
      response = await _client.get(uri).timeout(AppConfig.connectTimeout);
    } on TimeoutException {
      throw ApiException(ApiException.networkError, '万年历请求超时，请稍后再试');
    } on Exception {
      throw ApiException(ApiException.networkError, '万年历暂时取不到，请检查网络');
    }

    if (response.statusCode != 200) {
      throw ApiException(
        ApiException.networkError,
        '万年历暂时取不到（HTTP ${response.statusCode}）',
        httpStatus: response.statusCode,
      );
    }

    Map<String, dynamic>? decoded;
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map<String, dynamic>) decoded = body;
    } on FormatException {
      // 非 JSON 响应走下面的统一提示
    }

    final code = (decoded?['code'] as num?)?.toInt();
    if (decoded == null || code != 200) {
      throw ApiException(ApiException.networkError, '万年历服务繁忙，请稍后再试');
    }
    return decoded;
  }

  Future<AlmanacDay?> _readCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_todayCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final body = jsonDecode(raw);
      if (body is Map<String, dynamic>) return AlmanacDay.fromJson(body);
    } on FormatException {
      // 缓存损坏按未命中处理，重新请求
    }
    return null;
  }

  Future<void> _writeCache(Map<String, dynamic> json) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_todayCacheKey, jsonEncode(json));
  }

  /// 缓存 key 带日期：跨天自动失效，不用额外清理旧数据。
  static String get _todayCacheKey {
    final now = DateTime.now();
    return '$_cachePrefix${now.year}-${now.month}-${now.day}';
  }
}
