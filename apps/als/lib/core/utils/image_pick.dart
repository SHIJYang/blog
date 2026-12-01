import 'dart:io' show Platform;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

/// 选图结果：[precompressed] 表示移动端系统侧已完成 1600px/JPEG85 压缩。
class PickedImage {
  const PickedImage(this.file, {required this.precompressed});

  final XFile file;
  final bool precompressed;
}

/// 选一张图（统一入口）。
///
/// - Android/iOS：image_picker —— 系统相册照片选择器 / 相机（对齐原 Android
///   参考实现的 PickVisualMedia + 相机；file_selector 在手机上是「文件选择器」，
///   不适合选照片，2026-11-01 手机实测踩坑）；
/// - Web / 桌面：file_selector 文件对话框。
///
/// [allowCamera] 为 true 时（手机端）先弹「拍照 / 从相册选」二选一。
Future<PickedImage?> pickUploadImage(BuildContext context, {bool allowCamera = false}) async {
  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    ImageSource? source = ImageSource.gallery;
    if (allowCamera) {
      source = await showModalBottomSheet<ImageSource>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('拍一张'),
                onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_outlined),
                title: const Text('从相册选'),
                onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
              ),
            ],
          ),
        ),
      );
      if (source == null) return null; // 用户取消
    }
    final picker = ImagePicker();
    // maxWidth/quality 在移动端由系统侧完成压缩（等价 Android 参考实现的 1600px/JPEG85）
    final xfile = await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    return xfile == null ? null : PickedImage(xfile, precompressed: true);
  }

  const typeGroup = XTypeGroup(label: 'images', mimeTypes: ['image/']);
  final xfile = await openFile(acceptedTypeGroups: [typeGroup]);
  return xfile == null ? null : PickedImage(xfile, precompressed: false);
}
