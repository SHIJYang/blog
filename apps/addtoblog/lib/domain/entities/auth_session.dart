/// 登录会话。
///
/// token/role 来自登录响应；nickname / avatar / email 来自 `GET /api/auth/me`，
/// 登录后补拉一次（或启动恢复会话时校验 token），用于标题栏与账号面板展示。
class AuthSession {
  final String token;
  final String? username;
  final String? role;
  final String? nickname;
  final String? avatar;
  final String? email;

  const AuthSession({
    required this.token,
    this.username,
    this.role,
    this.nickname,
    this.avatar,
    this.email,
  });

  bool get isAuthorOrAdmin => role == 'AUTHOR' || role == 'ADMIN';

  /// 展示名：优先昵称，缺失时退回用户名。
  String? get displayName {
    final name = nickname?.trim();
    if (name != null && name.isNotEmpty) return name;
    return username;
  }

  /// 头像用的首字母，用户名缺失时退化成问号。
  String get initial {
    final name = displayName?.trim();
    if (name == null || name.isEmpty) return '?';
    return name.substring(0, 1).toUpperCase();
  }

  AuthSession copyWith({
    String? token,
    String? username,
    String? role,
    String? nickname,
    String? avatar,
    String? email,
  }) {
    return AuthSession(
      token: token ?? this.token,
      username: username ?? this.username,
      role: role ?? this.role,
      nickname: nickname ?? this.nickname,
      avatar: avatar ?? this.avatar,
      email: email ?? this.email,
    );
  }

  /// 用 `/api/auth/me` 的返回补全会话。
  factory AuthSession.fromProfileJson(String token, Map<String, dynamic> json) {
    return AuthSession(
      token: token,
      username: (json['username'] ?? '').toString(),
      role: (json['role'] ?? 'READER').toString(),
      nickname: (json['nickname'] ?? '').toString(),
      avatar: (json['avatar'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
    );
  }
}
