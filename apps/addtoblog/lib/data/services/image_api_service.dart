import 'dart:typed_data';

import 'package:http_parser/http_parser.dart';

import '../../core/constants/api_constants.dart';
import '../../core/constants/file_constants.dart';
import '../models/api_result.dart';
import 'api_client.dart';

/// 图片素材接口：封面图等。
class ImageApiService {
  final ApiClient _client;
  ImageApiService(this._client);

  /// 调用 POST /api/upload/image?isPrivate=0，multipart 字段名 `file`。
  ///
  /// 后端返回 `{ code: 200, message: "操作成功", data: { url, thumbnail_url } }`，
  /// 这里取 `url`；同时兼容 `data` 直接是字符串的老格式。
  Future<ApiResult<String>> upload(Uint8List bytes, String fileName) async {
    final raw = await _client.postMultipart<dynamic>(
      ApiConstants.uploadImage,
      fieldName: 'file',
      bytes: bytes,
      fileName: fileName,
      contentType: _mediaTypeOf(fileName),
      query: ApiConstants.uploadImageQuery,
    );

    if (!raw.isSuccess) {
      return ApiResult(code: raw.code, message: raw.message);
    }

    final url = _extractUrl(raw.data);
    if (url == null) {
      // 注意：不能沿用 raw.code（可能是 200），否则 isSuccess 会误判。
      return ApiResult.failure('上传接口未返回图片地址');
    }
    return ApiResult(code: raw.code, message: raw.message, data: url);
  }

  static String? _extractUrl(dynamic data) {
    if (data is String) {
      final value = data.trim();
      return value.isEmpty ? null : value;
    }
    if (data is Map) {
      // url 是原图，thumbnail_url 是缩略图，封面优先用原图。
      for (final key in const [
        'url',
        'thumbnail_url',
        'thumbnailUrl',
        'path',
        'src',
      ]) {
        final value = data[key];
        if (value is String && value.trim().isNotEmpty) return value.trim();
      }
    }
    return null;
  }

  static MediaType? _mediaTypeOf(String fileName) {
    return switch (FileConstants.extensionOf(fileName)) {
      'png' => MediaType('image', 'png'),
      'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
      'gif' => MediaType('image', 'gif'),
      'webp' => MediaType('image', 'webp'),
      'bmp' => MediaType('image', 'bmp'),
      _ => null,
    };
  }
}
