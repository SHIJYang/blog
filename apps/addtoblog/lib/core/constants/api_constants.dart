class ApiConstants {
  ApiConstants._();

  /// 后端地址，可切换为线上环境
  static const String baseUrl = 'https://api.qisont.art';

  // ---- 认证 ----
  static const String login = '/api/auth/login';

  /// 当前登录用户资料（登录后 / 启动恢复会话时校验 token 是否仍有效）
  static const String me = '/api/auth/me';

  /// 修改自己的昵称 / 邮箱 / 头像
  static const String profile = '/api/auth/profile';

  /// 自助修改密码（需原密码）
  static const String password = '/api/auth/password';

  // ---- 文章 ----
  static const String adminArticles = '/api/admin/articles';

  // ---- 素材（封面图等）----
  /// 图片上传接口：POST /api/upload/image
  /// multipart/form-data，文件字段名 `file`；
  /// 返回 { code: 200, data: { url, thumbnail_url } }。
  static const String uploadImage = '/api/upload/image';

  /// 上传参数：0 = 公开图（返回 CDN 地址），1 = 私有图。
  static const Map<String, String> uploadImageQuery = {'isPrivate': '0'};

  /// 后端返回的图片地址可能是相对路径（如 /uploads/a.png），
  /// 预览时需要拼成绝对地址。
  static String resolveAssetUrl(String url) {
    final value = url.trim();
    if (value.isEmpty) return value;
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('//')) return 'https:$value';
    return value.startsWith('/')
        ? '$baseUrl$value'
        : '$baseUrl/$value';
  }
}
