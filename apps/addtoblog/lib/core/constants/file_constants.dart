class FileConstants {
  FileConstants._();

  /// 允许上传的文件扩展名（小写，不带点）
  static const List<String> supportedExtensions = ['md', 'markdown', 'txt'];

  /// 封面图支持的扩展名（小写，不带点）
  static const List<String> imageExtensions = [
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
    'bmp',
  ];

  /// 单文件最大体积：10 MB
  static const int maxFileSizeBytes = 10 * 1024 * 1024;

  /// 封面图最大体积：5 MB
  static const int maxImageSizeBytes = 5 * 1024 * 1024;

  /// 摘要自动截取长度
  static const int summaryLength = 200;

  /// 取小写扩展名（不含点）；没有扩展名时返回空串。
  static String extensionOf(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return '';
    return fileName.substring(dot + 1).toLowerCase();
  }

  static bool isImage(String fileName) =>
      imageExtensions.contains(extensionOf(fileName));
}
