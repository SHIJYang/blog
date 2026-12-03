import '../../domain/entities/auth_session.dart';
import '../local/auth_local_store.dart';
import '../models/api_result.dart';
import '../services/auth_api_service.dart';

/// 认证仓库：负责登录、恢复本地会话、账号资料、退出登录。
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
    if (!result.isSuccess) return result;

    var session = result.data;
    // 业务码 200 却没有会话（例如后端返回空 data）不能当成功，
    // 否则界面只会显示“操作成功”却停在登录页。
    if (session == null) {
      return ApiResult.failure('登录失败：响应里没有会话信息');
    }

    // 登录响应只有 token/role，补拉一次资料拿昵称（失败不影响登录）
    final me = await _service.me(session.token);
    if (me.isSuccess && me.data != null) {
      session = me.data!;
    }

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

    // 回传补全后的会话（带昵称/邮箱），调用方拿到的就是最新资料
    return ApiResult(code: result.code, message: result.message, data: session);
  }

  /// 启动时恢复本地会话；没有或读取失败时返回 null（回到登录页）。
  ///
  /// 恢复后会请求一次 `/api/auth/me`：
  /// - 成功：顺带拿到昵称/头像，并把用户名以服务端为准写回本地；
  /// - 业务 401（token 过期、账号被禁用或删除）：清本地会话回登录页；
  /// - 网络异常：沿用本地会话（离线也要能打开界面）。
  Future<AuthSession?> restore() async {
    try {
      final saved = await _store.readSession();
      if (saved == null) return null;

      var session = AuthSession(
        token: saved.token,
        username: saved.username,
        role: saved.role,
      );
      _session = session;
      _service.applySession(session);

      final me = await _service.me(saved.token);
      if (me.isSuccess && me.data != null) {
        session = me.data!;
        _session = session;
        try {
          await _store.saveSession(
            SavedAuthSession(
              token: session.token,
              username: session.username,
              role: session.role,
            ),
          );
        } catch (_) {}
        return session;
      }

      if (me.code == 401) {
        await logout();
        return null;
      }

      return session;
    } catch (_) {
      return null;
    }
  }

  /// 重新拉一次资料（改完资料后同步标题栏）。
  Future<AuthSession?> refreshProfile() async {
    final current = _session;
    if (current == null) return null;
    final me = await _service.me(current.token);
    if (me.isSuccess && me.data != null) {
      _session = me.data;
      return _session;
    }
    return null;
  }

  /// 修改昵称 / 邮箱（头像传空串表示移除）。
  Future<ApiResult<AuthSession>> updateProfile({
    String? nickname,
    String? email,
    String? avatar,
  }) async {
    final current = _session;
    if (current == null) {
      return ApiResult.failure('登录已失效，请重新登录', code: 401);
    }
    final result = await _service.updateProfile(
      current.token,
      nickname: nickname,
      email: email,
      avatar: avatar,
    );
    if (result.isSuccess && result.data != null) {
      _session = result.data;
    }
    return result;
  }

  /// 自助改密（需原密码）。
  Future<ApiResult<void>> changePassword({
    required String oldPassword,
    required String newPassword,
  }) {
    return _service.changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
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
