import 'package:flutter/foundation.dart' show kReleaseMode;

/// 全局配置：后端地址、超时、开关。
///
/// 后端地址优先级：`--dart-define=ALS_BASE_URL=...` > release 生产域名 > debug 本机。
class AppConfig {
  const AppConfig._();

  /// 构建时覆盖（可选）：`flutter build apk --dart-define=ALS_BASE_URL=https://...`
  static const String _overrideBaseUrl = String.fromEnvironment('ALS_BASE_URL');

  /// 生产后端（公网经 Nginx 反代，源站同机）。
  static const String productionBaseUrl = 'https://api.qisont.art';

  /// 本机后端（`flutter run` 默认）：next-web `npm run dev` 的 3000 端口。
  static const String devBaseUrl = 'http://localhost:3000';

  /// 后端根地址（不带结尾斜杠）。
  ///
  /// 为什么 release 默认指向生产：2026-12-03 打过一个包忘了传 dart-define，
  /// 装到手机上连的是 localhost:8080（手机自己），表现为"网络请求失败，无法连接服务器"。
  /// 把生产地址兜成 release 缺省值，这类"忘了传参"不会再变成安装即不可用。
  static String get baseUrl {
    if (_overrideBaseUrl.isNotEmpty) return _overrideBaseUrl;
    return kReleaseMode ? productionBaseUrl : devBaseUrl;
  }

  /// 连接超时。
  static const Duration connectTimeout = Duration(seconds: 10);

  /// 接收超时（AI 接口可能偏慢，给足余量）。
  static const Duration receiveTimeout = Duration(seconds: 60);

  /// 应用展示名。
  static const String appName = '念生';

  /// 展示用版本号（与 pubspec.yaml 的 version 保持一致，改版本时一起改）。
  static const String version = '1.0.2+3';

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
