import 'dart:typed_data';

import '../models/api_result.dart';
import '../services/image_api_service.dart';

class ImageRepository {
  final ImageApiService _service;
  ImageRepository(this._service);

  /// 上传封面图，成功时返回后端给的图片地址。
  Future<ApiResult<String>> uploadCover(Uint8List bytes, String fileName) {
    return _service.upload(bytes, fileName);
  }
}
