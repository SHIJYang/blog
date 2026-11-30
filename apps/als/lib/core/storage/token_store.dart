import 'package:shared_preferences/shared_preferences.dart';

/// 已登录会话（登录接口只返回 token + role，用户名在登录时一并记住）。
class StoredSession {
  const StoredSession({required this.token, required this.role, required this.username});

  final String token;
  final String role;
  final String username;
}

/// Token / 解锁令牌的本地存储。
///
/// MVP（桌面 + Web）用 shared_preferences；Android/iOS 阶段换 flutter_secure_storage，
/// 只需要替换本类实现，调用方不变。
class TokenStore {
  static const _kToken = 'als.token';
  static const _kRole = 'als.role';
  static const _kUsername = 'als.username';
  static const _kSealedToken = 'als.sealedToken';

  SharedPreferences? _cache;

  Future<SharedPreferences> _prefs() async {
    return _cache ??= await SharedPreferences.getInstance();
  }

  /// 保存登录会话（覆盖旧会话）。
  Future<void> saveSession(StoredSession session) async {
    final p = await _prefs();
    await p.setString(_kToken, session.token);
    await p.setString(_kRole, session.role);
    await p.setString(_kUsername, session.username);
  }

  /// 读取已保存的会话；任一字段缺失即视为无效。
  Future<StoredSession?> readSession() async {
    final p = await _prefs();
    final token = p.getString(_kToken);
    if (token == null || token.isEmpty) return null;
    return StoredSession(
      token: token,
      role: p.getString(_kRole) ?? 'READER',
      username: p.getString(_kUsername) ?? '',
    );
  }

  /// 登出：清掉一切本地凭证（含封存解锁令牌）。
  Future<void> clearSession() async {
    final p = await _prefs();
    await p.remove(_kToken);
    await p.remove(_kRole);
    await p.remove(_kUsername);
    await p.remove(_kSealedToken);
  }

  // ---- 对话验证码免验证窗口（对齐 Android：本地记 10 分钟）----
  static const _kCaptchaFreeUntil = 'als.captchaFreeUntil';

  /// 窗口内发消息免验证码（服务端窗口 60 分钟，本地保守记 10 分钟）。
  Future<bool> isCaptchaFree() async {
    final p = await _prefs();
    final until = p.getInt(_kCaptchaFreeUntil) ?? 0;
    return DateTime.now().millisecondsSinceEpoch < until;
  }

  Future<void> markCaptchaFree() async {
    final p = await _prefs();
    await p.setInt(
      _kCaptchaFreeUntil,
      DateTime.now().millisecondsSinceEpoch + 10 * 60 * 1000,
    );
  }

  Future<void> clearCaptchaFree() async {
    final p = await _prefs();
    await p.remove(_kCaptchaFreeUntil);
  }

  /// 保存封存解锁令牌（服务端 5 分钟滑动过期，改 PIN 后会被吊销，需调用方清理）。
  Future<void> saveSealedToken(String token) async {
    final p = await _prefs();
    await p.setString(_kSealedToken, token);
  }

  Future<String?> readSealedToken() async {
    final p = await _prefs();
    return p.getString(_kSealedToken);
  }

  /// 改 PIN / 登出 / 服务端拒绝时清理解锁令牌。
  Future<void> clearSealedToken() async {
    final p = await _prefs();
    await p.remove(_kSealedToken);
  }
}
