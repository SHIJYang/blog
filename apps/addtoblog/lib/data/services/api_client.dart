import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/api_result.dart';

class ApiClient {
  final String baseUrl;

  /// 单次请求超时，避免网络异常时界面一直转圈。
  final Duration timeout;

  String? _token;

  ApiClient({
    required this.baseUrl,
    this.timeout = const Duration(seconds: 20),
  });

  String? get token => _token;
  bool get hasToken => _token != null && _token!.isNotEmpty;

  void setToken(String? token) => _token = token;
  void clearToken() => _token = null;

  Map<String, String> _headers() => {
    'Content-Type': 'application/json; charset=utf-8',
    if (hasToken) 'Authorization': 'Bearer $_token',
  };

  Future<ApiResult<T>> post<T>(
    String path,
    Map<String, dynamic> body, [
    T Function(dynamic)? fromData,
  ]) async {
    try {
      final resp = await http
          .post(
            Uri.parse('$baseUrl$path'),
            headers: _headers(),
            body: jsonEncode(body),
          )
          .timeout(timeout);
      return _decode<T>(resp, fromData);
    } on TimeoutException {
      return ApiResult.failure('请求超时，请检查网络后重试');
    } catch (e) {
      return ApiResult.failure('网络请求失败：$e');
    }
  }

  /// GET 请求（当前用户资料等只读接口）。
  Future<ApiResult<T>> get<T>(
    String path, {
    Map<String, String> query = const {},
    T Function(dynamic)? fromData,
  }) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (query.isNotEmpty) {
        uri = uri.replace(queryParameters: {...uri.queryParameters, ...query});
      }
      final resp = await http.get(uri, headers: _headers()).timeout(timeout);
      return _decode<T>(resp, fromData);
    } on TimeoutException {
      return ApiResult.failure('请求超时，请检查网络后重试');
    } catch (e) {
      return ApiResult.failure('网络请求失败：$e');
    }
  }

  /// PUT 请求（修改资料 / 修改密码）。
  Future<ApiResult<T>> put<T>(
    String path,
    Map<String, dynamic> body, [
    T Function(dynamic)? fromData,
  ]) async {
    try {
      final resp = await http
          .put(
            Uri.parse('$baseUrl$path'),
            headers: _headers(),
            body: jsonEncode(body),
          )
          .timeout(timeout);
      return _decode<T>(resp, fromData);
    } on TimeoutException {
      return ApiResult.failure('请求超时，请检查网络后重试');
    } catch (e) {
      return ApiResult.failure('网络请求失败：$e');
    }
  }

  /// 上传文件（multipart/form-data）。
  ///
  /// 只带一个文件字段，不手动设置 Content-Type：由 http 自己生成 boundary，
  /// 否则会破坏 multipart 的解析。
  Future<ApiResult<T>> postMultipart<T>(
    String path, {
    required String fieldName,
    required Uint8List bytes,
    required String fileName,
    MediaType? contentType,
    Map<String, String> query = const {},
    Map<String, String> fields = const {},
    T Function(dynamic)? fromData,
  }) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (query.isNotEmpty) {
        uri = uri.replace(
          queryParameters: {...uri.queryParameters, ...query},
        );
      }
      final request = http.MultipartRequest('POST', uri);
      if (hasToken) {
        request.headers['Authorization'] = 'Bearer $_token';
      }
      request.fields.addAll(fields);
      request.files.add(
        http.MultipartFile.fromBytes(
          fieldName,
          bytes,
          filename: fileName,
          contentType: contentType,
        ),
      );

      final streamed = await request.send().timeout(timeout);
      final resp = await http.Response.fromStream(streamed).timeout(timeout);
      return _decode<T>(resp, fromData);
    } on TimeoutException {
      return ApiResult.failure('上传超时，请检查网络后重试');
    } catch (e) {
      return ApiResult.failure('上传失败：$e');
    }
  }

  ApiResult<T> _decode<T>(http.Response resp, T Function(dynamic)? fromData) {
    final raw = utf8.decode(resp.bodyBytes, allowMalformed: true);
    if (raw.isEmpty) {
      return ApiResult(
        code: resp.statusCode,
        message: resp.statusCode == 200 ? '操作成功' : 'HTTP ${resp.statusCode}',
      );
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return ApiResult.failure('响应格式异常', code: resp.statusCode);
      }
      return ApiResult.fromJson(decoded, fromData);
    } catch (e) {
      return ApiResult.failure('解析响应失败：$e', code: resp.statusCode);
    }
  }
}
