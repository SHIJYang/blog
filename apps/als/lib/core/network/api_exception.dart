/// 统一业务/网络异常。
///
/// - [code]：后端 `Result.code`；网络层失败（连不上、超时、非 JSON 响应）为 -1。
/// - [httpStatus]：底层 HTTP 状态码；业务错误与 HTTP 状态解耦（后端业务错误也是 HTTP 200）。
class ApiException implements Exception {
  ApiException(this.code, this.message, {this.httpStatus});

  /// 网络层失败（无法连接 / 超时 / 响应不是约定 JSON）。
  static const int networkError = -1;

  final int code;
  final String message;
  final int? httpStatus;

  /// body code == 401：凭证失效（登录失败或被判定掉线）。
  bool get isUnauthorized => code == 401;

  @override
  String toString() => 'ApiException($code, $message)';
}
