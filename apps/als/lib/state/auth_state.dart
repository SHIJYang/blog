import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/storage/local_cache.dart';
import '../core/storage/token_store.dart';
import '../data/models/user_profile.dart';
import '../data/services/auth_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

/// 全局登录态。
///
/// - 启动时 [bootstrap] 从 TokenStore 恢复会话（JWT 7 天），并静默续期 + 拉一次资料；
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

  /// 当前用户完整资料；未拉到时为 null，界面需兜底。
  UserProfile? profile;

  bool get isAuthenticated => status == AuthStatus.authenticated;

  /// 展示名：优先昵称，其次用户名。
  String get displayName {
    final nickname = profile?.nickname.trim() ?? '';
    if (nickname.isNotEmpty) return nickname;
    return username;
  }

  /// 头像地址（可能为空）。
  String get avatarUrl => profile?.avatar ?? '';

  AuthService _service() => AuthService(_api);

  /// 资料缓存键：按用户名隔离，登出时按 `u.<username>.` 前缀清理。
  String? _profileCacheKey([String? name]) {
    final u = (name ?? username).trim();
    return u.isEmpty ? null : 'u.$u.profile';
  }

  Future<UserProfile?> _readCachedProfile() async {
    final key = _profileCacheKey();
    if (key == null) return null;
    final raw = await LocalCache.read(key);
    if (raw is! Map<String, dynamic>) return null;
    final parsed = UserProfile.fromJson(raw);
    return parsed.username.isEmpty ? null : parsed;
  }

  Future<void> _writeCachedProfile(UserProfile info) async {
    final key = _profileCacheKey(info.username.isNotEmpty ? info.username : username);
    if (key == null) return;
    await LocalCache.write(key, info.toJson());
  }

  /// App 启动恢复会话。
  Future<void> bootstrap() async {
    final session = await _store.readSession();
    if (session == null || session.token.isEmpty) {
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    token = session.token;
    role = session.role;
    username = session.username;
    status = AuthStatus.authenticated;
    notifyListeners();

    // 先用上次缓存的资料回填昵称/头像（离线或网络慢时也能立即正确展示），
    // 再由下面的 loadProfile 拉取最新资料覆盖缓存。
    final cached = await _readCachedProfile();
    if (cached != null && token == session.token) {
      profile = cached;
      notifyListeners();
    }

    // 主动续期：距上次登录超过 3 天的用户会被换发新票，
    // 避免活跃用户在第 8 天突然掉线。失败（含 token 过期）交给 onUnauthorized。
    await _tryRefresh();
    // 拉资料：失败不影响进入 App（401 已经在上一步触发登出）
    try {
      await loadProfile();
    } catch (_) {
      // 忽略：离线时也要能用本地缓存的身份进入
    }
  }

  Future<void> _tryRefresh() async {
    if (token == null || token!.isEmpty) return;
    try {
      final refreshed = await _service().refresh();
      if (refreshed.token.isNotEmpty) {
        token = refreshed.token;
        if (refreshed.role.isNotEmpty) role = refreshed.role;
        await _store.saveSession(StoredSession(
          token: token!,
          role: role,
          username: username,
        ));
      }
    } catch (_) {
      // 续期失败不打断启动流程，后续请求会暴露真实状态
    }
  }

  /// 拉取（或刷新）当前用户资料。
  Future<void> loadProfile() async {
    final current = token;
    if (current == null || current.isEmpty) return;
    final info = await _service().me();
    // 请求期间可能已经登出，别把旧资料写回去
    if (token != current) return;
    profile = info;
    role = info.role.isNotEmpty ? info.role : role;
    username = info.username.isNotEmpty ? info.username : username;
    await _store.saveSession(StoredSession(
      token: current,
      role: role,
      username: username,
    ));
    await _writeCachedProfile(info);
    notifyListeners();
  }

  /// 登录。失败抛 ApiException（如 401 用户名或密码错误、429 尝试过于频繁）。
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
    // 同账号重新登录：先用上次缓存的资料占位（昵称/头像），随后 loadProfile 刷新
    profile = await _readCachedProfile();
    notifyListeners();
    // 登录后顺手拉资料，失败不阻塞
    try {
      await loadProfile();
    } catch (_) {}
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

  /// 修改昵称 / 邮箱 / 头像。头像传空串表示移除。
  Future<void> updateProfile({
    String? nickname,
    String? email,
    String? avatar,
  }) async {
    final info = await _service().updateProfile(
      nickname: nickname,
      email: email,
      avatar: avatar,
    );
    profile = info;
    username = info.username.isNotEmpty ? info.username : username;
    role = info.role.isNotEmpty ? info.role : role;
    await _writeCachedProfile(info);
    notifyListeners();
  }

  /// 上传头像并立即写回资料，返回新地址。
  Future<String> uploadAvatar(Uint8List bytes, String filename) async {
    final url = await _service().uploadAvatar(bytes, filename);
    await updateProfile(avatar: url);
    return url;
  }

  /// 自助改密（需原密码）。
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _service().changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
  }

  void _handleUnauthorized() {
    logout(reason: '登录已失效，请重新登录');
  }

  /// 登出：清本地凭证（含封存解锁令牌）与该用户名下的本地缓存，并回登录页。
  void logout({String? reason}) {
    final name = username.trim();
    if (name.isNotEmpty) {
      // 清掉 u.<username>.*（资料 / 年度报告 / 情绪统计 / 阶段状态等），换账号不串数据
      LocalCache.clearPrefix('u.$name.');
    }
    token = null;
    role = '';
    username = '';
    profile = null;
    status = AuthStatus.unauthenticated;
    _store.clearSession();
    _store.clearSealedToken();
    notifyListeners();
  }
}
