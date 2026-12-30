import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../storage/local_cache.dart';
import '../storage/token_store.dart';
import 'api_exception.dart';

/// 登录失效回调：body code==401 或 HTTP 401/403 空 body（Spring Security 默认拒绝）时触发。
typedef UnauthorizedCallback = void Function();

/// 统一 HTTP 客户端。
///
/// 约定（与 backend 对齐）：
/// - 成功：HTTP 200 + `{code:200, message, data}`，本类直接返回 `data`；
/// - 业务失败：HTTP 200 + code!=200 → 抛 [ApiException]，调用方只提示、不清登录态；
/// - 掉线：body code==401，或 HTTP 401/403 且响应不是约定 JSON
///   （Security 过滤器对未登录请求回 403 空 body）→ 触发 [onUnauthorized] 清 token 回登录页；
/// - 封存解锁令牌：`sealed: true` 时自动带 `X-Sealed-Token` 头。
class ApiClient {
  ApiClient(this._tokenStore, {http.Client? client, this.onUnauthorized})
      : _client = client ?? http.Client();

  final TokenStore _tokenStore;
  final http.Client _client;

  /// 登录失效回调（AuthState 在构造时挂上）。可变以便测试替换。
  UnauthorizedCallback? onUnauthorized;

  // ---------------------------------------------------------------------------
  // 便捷方法
  // ---------------------------------------------------------------------------

  /// GET。
  ///
  /// [cacheTtl] 非空时启用本地缓存（SharedPreferences）：
  /// - 命中新鲜缓存直接返回，不发网络请求；
  /// - [bypassCache] 为 true 时跳过读缓存（下拉刷新），成功后覆盖缓存；
  /// - 封存请求（sealed=true）与无归属用户（auth=true 但无会话用户名）不落盘；
  /// - auth=true 的缓存按用户名隔离（`u.<username>.*`），登出时清空；
  /// - auth=false 的公开读缓存放 `a.*`。
  Future<dynamic> get(
    String path, {
    Map<String, String>? query,
    bool auth = true,
    bool sealed = false,
    Duration? cacheTtl,
    bool bypassCache = false,
  }) async {
    final uri = _uri(path, query);
    String? cacheKey;
    if (cacheTtl != null && !sealed) {
      cacheKey = await _cacheKey(path, query, auth);
      if (cacheKey != null && !bypassCache) {
        final cached = await LocalCache.read(cacheKey, ttl: cacheTtl);
        if (cached != null) return cached;
      }
    }
    final data = await _send(http.Request('GET', uri), auth: auth, sealed: sealed);
    if (cacheKey != null && data != null) {
      await LocalCache.write(cacheKey, data);
    }
    return data;
  }

  /// 拼缓存键：`<scope><path>?<sorted query>`。
  /// auth 请求必须带用户名，否则返回 null（不缓存，避免无主数据串号）。
  Future<String?> _cacheKey(String path, Map<String, String>? query, bool auth) async {
    final String scope;
    if (auth) {
      final session = await _tokenStore.readSession();
      final username = session?.username.trim() ?? '';
      if (username.isEmpty) return null;
      scope = 'u.$username';
    } else {
      scope = 'a';
    }
    final q = query ?? const <String, String>{};
    final keys = q.keys.toList()..sort();
    final queryPart = keys.map((k) => '$k=${q[k]}').join('&');
    return '$scope.$path${queryPart.isEmpty ? '' : '?$queryPart'}';
  }

  Future<dynamic> post(String path, {Object? body, bool auth = true, bool sealed = false}) {
    final uri = _uri(path, null);
    final req = http.Request('POST', uri)..body = jsonEncode(body ?? <String, dynamic>{});
    return _send(req, auth: auth, sealed: sealed);
  }

  /// POST 流式响应（SSE）：返回未读取的 [StreamedResponse]，由调用方解析事件流。
  Future<http.StreamedResponse> postStreaming(
    String path, {
    Object? body,
    bool auth = true,
    bool sealed = false,
  }) async {
    final uri = _uri(path, null);
    final request = http.Request('POST', uri)
      ..body = jsonEncode(body ?? <String, dynamic>{});
    request.headers.addAll(await _headers(auth: auth, sealed: sealed));
    request.headers['Accept'] = 'text/event-stream, application/json';
    try {
      return await _client.send(request).timeout(AppConfig.receiveTimeout);
    } on TimeoutException {
      throw ApiException(ApiException.networkError, '请求超时，请稍后再试');
    } on Exception catch (e) {
      final url = request.url.toString();
      final brief = e.toString().replaceAll('\n', ' ');
      final trimmed = brief.length > 140 ? brief.substring(0, 140) : brief;
      throw ApiException(
        ApiException.networkError,
        '无法连接服务（$url）：$trimmed',
      );
    }
  }

  /// 非 SSE 回退：按既有 Result 契约解析整包 JSON 响应。
  Future<dynamic> decodeStreamedJson(http.StreamedResponse response) async {
    final body = await response.stream.bytesToString();
    return _handleResponse(
      http.Response(body, response.statusCode, headers: response.headers),
    );
  }

  Future<dynamic> put(String path, {Object? body, bool auth = true, bool sealed = false}) {
    final uri = _uri(path, null);
    final req = http.Request('PUT', uri)..body = jsonEncode(body ?? <String, dynamic>{});
    return _send(req, auth: auth, sealed: sealed);
  }

  Future<dynamic> patch(String path, {Object? body, bool auth = true, bool sealed = false}) {
    final uri = _uri(path, null);
    final req = http.Request('PATCH', uri)..body = jsonEncode(body ?? <String, dynamic>{});
    return _send(req, auth: auth, sealed: sealed);
  }

  Future<dynamic> delete(String path, {Object? body, bool auth = true}) {
    final uri = _uri(path, null);
    final req = http.Request('DELETE', uri)..body = jsonEncode(body ?? <String, dynamic>{});
    return _send(req, auth: auth);
  }

  /// multipart 上传（照片 / 对话图片）。sealed=true 时带 X-Sealed-Token。
  Future<dynamic> postMultipart(
    String path, {
    required String fileField,
    required List<int> fileBytes,
    required String filename,
    Map<String, String> fields = const {},
    bool auth = true,
    bool sealed = false,
  }) async {
    final uri = _uri(path, null);
    final req = http.MultipartRequest('POST', uri)
      ..files.add(http.MultipartFile.fromBytes(fileField, fileBytes, filename: filename))
      ..fields.addAll(fields);
    return _send(req, auth: auth, sealed: sealed);
  }

  // ---------------------------------------------------------------------------
  // 内部实现
  // ---------------------------------------------------------------------------

  Uri _uri(String path, Map<String, String>? query) {
    final base = AppConfig.baseUrl.endsWith('/')
        ? AppConfig.baseUrl.substring(0, AppConfig.baseUrl.length - 1)
        : AppConfig.baseUrl;
    return Uri.parse('$base$path').replace(queryParameters: query);
  }

  Future<Map<String, String>> _headers({required bool auth, bool sealed = false}) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (auth) {
      final session = await _tokenStore.readSession();
      if (session != null && session.token.isNotEmpty) {
        headers['Authorization'] = 'Bearer ${session.token}';
      }
    }
    if (sealed) {
      final sealedToken = await _tokenStore.readSealedToken();
      if (sealedToken != null && sealedToken.isNotEmpty) {
        headers['X-Sealed-Token'] = sealedToken;
      }
    }
    return headers;
  }

  Future<dynamic> _send(http.BaseRequest request, {required bool auth, bool sealed = false}) async {
    request.headers.addAll(await _headers(auth: auth, sealed: sealed));
    http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(AppConfig.receiveTimeout),
      );
    } on TimeoutException {
      throw ApiException(ApiException.networkError, '请求超时，请稍后再试');
    } on Exception catch (e) {
      // ClientException / SocketException / HandshakeException 等。
      // 文案里带上「实际请求的地址 + 底层原因」：手机端排障时，
      // 一眼能看出是连错了 host（如残留 localhost）、DNS 还是 TLS 握手失败。
      final url = request.url.toString();
      final brief = e.toString().replaceAll('\n', ' ');
      final trimmed = brief.length > 140 ? brief.substring(0, 140) : brief;
      throw ApiException(
        ApiException.networkError,
        '无法连接服务器 $url（$trimmed）',
      );
    }
    return _handleResponse(response);
  }

  dynamic _handleResponse(http.Response response) {
    final body = response.body;
    Map<String, dynamic>? result;
    if (body.isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) result = decoded;
      } on FormatException {
        // 非 JSON：走下面的 HTTP 状态兜底
      }
    }

    // 约定 JSON：按业务码分发
    if (result != null && result['code'] != null) {
      final code = (result['code'] as num?)?.toInt() ?? 0;
      final message = (result['message'] ?? '').toString();
      if (code == 200) return result['data'];
      if (code == 401) {
        onUnauthorized?.call();
        throw ApiException(code, message.isEmpty ? '登录已失效' : message, httpStatus: response.statusCode);
      }
      throw ApiException(code, message.isEmpty ? '操作失败' : message, httpStatus: response.statusCode);
    }

    // 非 JSON 响应：Security 层的未登录拒绝（403 空 body）视为掉线
    if (response.statusCode == 401 || response.statusCode == 403) {
      onUnauthorized?.call();
      throw ApiException(401, '登录已失效，请重新登录', httpStatus: response.statusCode);
    }
    throw ApiException(
      ApiException.networkError,
      '请求失败（HTTP ${response.statusCode}）',
      httpStatus: response.statusCode,
    );
  }

  // ---------------------------------------------------------------------------
  // 图片 URL
  // ---------------------------------------------------------------------------

  /// 拼接受控照片 URL：`<baseUrl>/api/memory/photo/{id}?token=<JWT>[&sealedToken=..]`。
  ///
  /// - 相对路径（受控存储，storage=1）必须带 token（图片组件加不了 header）；
  /// - 绝对 http(s)（历史 picui，storage=2）原样返回，不强加 token；
  /// - 封存记忆的照片额外带 `sealedToken` query（后端 TOKEN_PARAM）。
  static String resolveImageUrl(String url, {String? token, String? sealedToken}) {
    if (url.isEmpty) return url;
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    final base = AppConfig.baseUrl.endsWith('/')
        ? AppConfig.baseUrl.substring(0, AppConfig.baseUrl.length - 1)
        : AppConfig.baseUrl;
    var full = '$base$url';
    final params = <String>[];
    if (token != null && token.isNotEmpty) params.add('token=${Uri.encodeComponent(token)}');
    if (sealedToken != null && sealedToken.isNotEmpty) {
      params.add('sealedToken=${Uri.encodeComponent(sealedToken)}');
    }
    if (params.isNotEmpty) full += (full.contains('?') ? '&' : '?') + params.join('&');
    return full;
  }
}
