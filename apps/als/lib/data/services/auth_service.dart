import '../../core/network/api_client.dart';

/// 登录会话（后端登录返回 {token, role}）。
class AuthSession {
  const AuthSession({required this.token, required this.role});

  final String token;
  final String role;
}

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
}
