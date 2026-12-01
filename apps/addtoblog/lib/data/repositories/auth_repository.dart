import '../../domain/entities/auth_session.dart';
import '../local/auth_local_store.dart';
import '../models/api_result.dart';
import '../services/auth_api_service.dart';

/// 认证仓库：负责登录、恢复本地会话、退出登录。
///
/// 登录成功后按用户选择把会话写入本地（“在本机保持登录”），
/// 退出登录时清除本地 token，但保留用户名用于下次预填。
class AuthRepository {
  final AuthApiService _service;
  final AuthLocalStore _store;

  AuthSession? _session;

  AuthRepository(this._service, this._store);

  AuthSession? get session => _session;

  bool get isSignedIn => _session != null;

  Future<ApiResult<AuthSession>> login(
    String username,
    String password, {
    bool remember = true,
  }) async {
    final result = await _service.login(username, password);
    final session = result.data;

    // 业务码 200 却没有会话（例如后端返回空 data）不能当成功，
    // 否则界面只会显示“操作成功”却停在登录页。
    if (result.isSuccess && session == null) {
      return ApiResult.failure('登录失败：响应里没有会话信息');
    }

    if (result.isSuccess && session != null) {
      _session = session;
      _service.applySession(session);
      // 本地存储写失败（磁盘/权限问题）不该让这次登录失败，
      // 只是下次启动需要重新登录。
      try {
        await _store.saveLastUsername(session.username ?? username);
        if (remember) {
          await _store.saveSession(
            SavedAuthSession(
              token: session.token,
              username: session.username,
              role: session.role,
            ),
          );
        } else {
          await _store.clearSession();
        }
      } catch (_) {
        // 忽略本地持久化异常。
      }
    }
    return result;
  }

  /// 启动时恢复本地会话；没有或读取失败时返回 null（回到登录页）。
  Future<AuthSession?> restore() async {
    try {
      final saved = await _store.readSession();
      if (saved == null) return null;

      final session = AuthSession(
        token: saved.token,
        username: saved.username,
        role: saved.role,
      );
      _session = session;
      _service.applySession(session);
      return session;
    } catch (_) {
      return null;
    }
  }

  Future<String?> lastUsername() async {
    try {
      return await _store.readLastUsername();
    } catch (_) {
      return null;
    }
  }

  Future<void> logout() async {
    _session = null;
    _service.applySession(null);
    try {
      await _store.clearSession();
    } catch (_) {
      // 清理失败不影响本地登出状态。
    }
  }
}
