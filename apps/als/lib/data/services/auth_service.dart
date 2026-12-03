import 'dart:typed_data';

import '../../core/network/api_client.dart';
import '../models/user_profile.dart';

/// 登录会话（后端登录返回 {token, role}）。
class AuthSession {
  const AuthSession({required this.token, required this.role});

  final String token;
  final String role;
}

/// 认证与账号资料相关接口。
///
/// 与 Web 端 `frontend/src/api/auth.js`、next-web `app/api/auth/*` 一一对应，
/// 四端共用一套契约：登录发 7 天 JWT，资料/改密都要求带 token。
class AuthService {
  AuthService(this._client);

  final ApiClient _client;

  /// POST /api/auth/login。账密错误 → 业务 code 401。
  Future<AuthSession> login(String username, String password) async {
    final data = await _client.post('/api/auth/login', body: {
      'username': username,
      'password': password,
    }, auth: false);
    final m = data as Map<String, dynamic>;
    return AuthSession(token: (m['token'] ?? '').toString(), role: (m['role'] ?? 'READER').toString());
  }

  /// POST /api/auth/register。
  Future<void> register({
    required String username,
    required String password,
    required String nickname,
    required String email,
  }) async {
    await _client.post('/api/auth/register', body: {
      'username': username,
      'password': password,
      'nickname': nickname,
      'email': email,
    }, auth: false);
  }

  /// GET /api/auth/me。token 失效 → 业务 code 401（ApiClient 会顺带清登录态）。
  Future<UserProfile> me() async {
    final data = await _client.get('/api/auth/me');
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  /// PUT /api/auth/profile。null 表示"这项不改"，空串表示清空（头像）。
  Future<UserProfile> updateProfile({
    String? nickname,
    String? email,
    String? avatar,
  }) async {
    final body = <String, dynamic>{};
    if (nickname != null) body['nickname'] = nickname;
    if (email != null) body['email'] = email;
    if (avatar != null) body['avatar'] = avatar;

    final data = await _client.put('/api/auth/profile', body: body);
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  /// PUT /api/auth/password。原密码错 → 业务 code 400。
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await _client.put('/api/auth/password', body: {
      'oldPassword': oldPassword,
      'newPassword': newPassword,
    });
  }

  /// POST /api/auth/refresh：静默续期，返回新 token。
  Future<AuthSession> refresh() async {
    final data = await _client.post('/api/auth/refresh', body: const {});
    final m = (data as Map<String, dynamic>?) ?? const <String, dynamic>{};
    return AuthSession(token: (m['token'] ?? '').toString(), role: (m['role'] ?? '').toString());
  }

  /// POST /api/upload/image：上传头像，返回公网 URL。
  /// 后端 data 形如 `{url, thumbnail_url}`，这里做兼容取值。
  Future<String> uploadAvatar(Uint8List bytes, String filename) async {
    final data = await _client.postMultipart(
      '/api/upload/image',
      fileField: 'file',
      fileBytes: bytes,
      filename: filename,
    );
    final m = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    final links = m['links'] is Map ? (m['links'] as Map) : const {};
    final url = (m['url'] ?? links['url'] ?? m['thumbnail_url'] ?? '').toString();
    if (url.isEmpty) {
      throw StateError('上传成功但未返回图片地址');
    }
    return url;
  }
}
