/// 当前登录用户资料（对应 GET /api/auth/me）。
///
/// 与 `AuthSession` 的区别：Session 只有 token/role（登录那一刻就知道），
/// 这里是从库里读回来的完整资料，用于「我的」页展示与个人资料编辑。
class UserProfile {
  const UserProfile({
    required this.id,
    required this.username,
    required this.nickname,
    required this.email,
    required this.role,
    this.avatar,
    this.status = 1,
    this.createTime,
    this.lastLoginTime,
  });

  final int id;
  final String username;
  final String nickname;
  final String email;
  final String role;
  final String? avatar;
  final int status;
  final DateTime? createTime;
  final DateTime? lastLoginTime;

  /// 展示名：昵称为空时退回用户名，避免界面出现空白。
  String get displayName {
    final name = nickname.trim();
    return name.isEmpty ? username : name;
  }

  String get initial {
    final name = displayName.trim();
    return name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: (json['username'] ?? '').toString(),
      nickname: (json['nickname'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'READER').toString(),
      avatar: (json['avatar'] as String?)?.trim().isEmpty == true
          ? null
          : json['avatar']?.toString(),
      status: (json['status'] as num?)?.toInt() ?? 1,
      createTime: DateTime.tryParse((json['createTime'] ?? '').toString()),
      lastLoginTime: DateTime.tryParse((json['lastLoginTime'] ?? '').toString()),
    );
  }

  /// 序列化用于本地缓存（键名与 GET /api/auth/me 返回一致）。
  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'nickname': nickname,
        'email': email,
        'role': role,
        'avatar': avatar,
        'status': status,
        'createTime': createTime?.toIso8601String(),
        'lastLoginTime': lastLoginTime?.toIso8601String(),
      };
}
