/// 全局配置：后端地址、超时、开关。
///
/// Web/桌面默认连本机后端；要指到别的后端时用 dart-define 覆盖：
/// `flutter run --dart-define=ALS_BASE_URL=https://blog.example.com`
class AppConfig {
  const AppConfig._();

  /// 后端根地址（不带结尾斜杠）。
  static const String baseUrl = String.fromEnvironment(
    'ALS_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

  /// 连接超时。
  static const Duration connectTimeout = Duration(seconds: 10);

  /// 接收超时（AI 接口可能偏慢，给足余量）。
  static const Duration receiveTimeout = Duration(seconds: 60);

  /// 应用展示名。
  static const String appName = '拾光';
}
