import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/storage/token_store.dart';
import '../data/services/auth_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// 全局登录态。
///
/// - 启动时 [bootstrap] 从 TokenStore 恢复会话（JWT 7 天）；
/// - 任何请求判定掉线（ApiClient.onUnauthorized）→ 自动 [logout] 回登录页；
/// - 业务 403（无权 / PIN 错误）只抛 ApiException 提示，不影响登录态。
class AuthState extends ChangeNotifier {
  AuthState(this._api, this._store) {
    _api.onUnauthorized = _handleUnauthorized;
  }

  final ApiClient _api;
  final TokenStore _store;

  AuthStatus status = AuthStatus.unknown;
  String? token;
  String role = '';
  String username = '';

  bool get isAuthenticated => status == AuthStatus.authenticated;

  AuthService _service() => AuthService(_api);

  /// App 启动恢复会话。
  Future<void> bootstrap() async {
    final session = await _store.readSession();
    if (session == null || session.token.isEmpty) {
      status = AuthStatus.unauthenticated;
    } else {
      token = session.token;
      role = session.role;
      username = session.username;
      status = AuthStatus.authenticated;
    }
    notifyListeners();
  }

  /// 登录。失败抛 ApiException（如 401 用户名或密码错误）。
  Future<void> login(String username, String password) async {
    final session = await _service().login(username, password);
    this.username = username;
    role = session.role;
    token = session.token;
    status = AuthStatus.authenticated;
    await _store.saveSession(StoredSession(
      token: session.token,
      role: session.role,
      username: username,
    ));
    notifyListeners();
  }

  /// 注册（成功后回登录页手输，不自动登录）。
  Future<void> register({
    required String username,
    required String password,
    required String nickname,
    required String email,
  }) async {
    await _service().register(
      username: username,
      password: password,
      nickname: nickname,
      email: email,
    );
  }

  void _handleUnauthorized() {
    logout(reason: '登录已失效，请重新登录');
  }

  /// 登出：清本地凭证（含封存解锁令牌）并回登录页。
  void logout({String? reason}) {
    token = null;
    role = '';
    username = '';
    status = AuthStatus.unauthenticated;
    _store.clearSession();
    _store.clearSealedToken();
    notifyListeners();
  }
}
