import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 上传前压缩：最大边 1600px + JPEG 85%（对齐 Android 参考实现，
/// 体积通常降 5-10 倍，明显加快上传）。解码失败则原样返回。
Uint8List compressForUpload(Uint8List bytes) {
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    const maxSide = 1600;
    final scaled = (decoded.width <= maxSide && decoded.height <= maxSide)
        ? decoded
        : img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? maxSide : null,
            height: decoded.height > decoded.width ? maxSide : null,
          );
    return Uint8List.fromList(img.encodeJpg(scaled, quality: 85));
  } on Object {
    return bytes;
  }
}
