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
  static const String appName = '念生';

  // ---- 万年历（接口盒 getday） ----
  // 默认内置项目自己的 ID/KEY，可用 dart-define 覆盖：
  // `flutter build apk --dart-define=ALS_ALMANAC_ID=xxx --dart-define=ALS_ALMANAC_KEY=yyy`

  /// 万年历接口地址。
  static const String almanacEndpoint =
      'https://cn.apihz.cn/api/time/getday.php';

  /// 接口用户 ID。
  static const String almanacApiId = String.fromEnvironment(
    'ALS_ALMANAC_ID',
    defaultValue: '10024297',
  );

  /// 接口通讯秘钥。
  static const String almanacApiKey = String.fromEnvironment(
    'ALS_ALMANAC_KEY',
    defaultValue: 'dc1be253d474e591a707f5d1bee40124',
  );
}
