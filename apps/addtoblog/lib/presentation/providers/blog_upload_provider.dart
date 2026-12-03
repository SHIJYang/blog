import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../core/constants/api_constants.dart';
import '../../core/constants/file_constants.dart';
import '../../core/utils/file_parser.dart';
import '../../data/repositories/article_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/image_repository.dart';
import '../../domain/entities/article.dart';

enum UploadStage {
  /// 启动时读取本地登录信息
  restoring,
  login,
  drop,
  edit,
  submitting,
  done,
}

/// 页面状态机：登录 → 选择文件 → 编辑发布 → 完成。
class BlogUploadProvider extends ChangeNotifier {
  final AuthRepository authRepository;
  final ArticleRepository articleRepository;
  final ImageRepository imageRepository;

  BlogUploadProvider({
    required this.authRepository,
    required this.articleRepository,
    required this.imageRepository,
    String? initialUsername,
  }) : _lastUsername = initialUsername;

  UploadStage _stage = UploadStage.restoring;
  bool _isLoading = false;
  bool _rememberMe = true;
  bool _disposed = false;
  String? _error;
  String? _lastUsername;
  String? _username;
  String? _publishedTitle;

  ParsedFile? _parsedFile;
  String? _fileName;

  /// 封面图：上传成功后后端返回的地址（原样提交），以及本地文件名（仅展示）。
  String? _coverImageUrl;
  String? _coverFileName;
  bool _uploadingCover = false;

  ArticleStatus _status = ArticleStatus.published;
  bool _allowComment = true;

  final TextEditingController titleController = TextEditingController();
  final TextEditingController summaryController = TextEditingController();

  // ---------- Getter ----------
  UploadStage get stage => _stage;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _stage == UploadStage.submitting;
  bool get rememberMe => _rememberMe;
  String? get error => _error;

  /// 最近一次登录用的用户名（退出后仍保留，用于登录页预填）。
  String? get lastUsername => _lastUsername;

  /// 当前登录用户名（来自会话）。
  String? get username => _username;

  /// 展示名：优先昵称，其次用户名。
  String? get displayName =>
      authRepository.session?.displayName ?? _username;

  /// 当前账号邮箱（资料面板回填用）。
  String? get email => authRepository.session?.email;

  /// 当前账号角色。
  String? get role => authRepository.session?.role;

  ParsedFile? get parsedFile => _parsedFile;
  String? get fileName => _fileName;
  String? get publishedTitle => _publishedTitle;
  ArticleStatus get status => _status;
  bool get allowComment => _allowComment;

  /// 提交给后端的 coverImage 原值。
  String? get coverImageUrl => _coverImageUrl;

  /// 预览用的绝对地址（后端可能返回 /uploads/xxx.png 这类相对路径）。
  String? get coverImagePreviewUrl {
    final url = _coverImageUrl;
    return url == null ? null : ApiConstants.resolveAssetUrl(url);
  }

  String? get coverFileName => _coverFileName;
  bool get isUploadingCover => _uploadingCover;
  bool get hasCover => _coverImageUrl != null;

  // ---------- 初始化 ----------
  /// 启动时恢复本地登录状态：有 token 直接进入上传，否则回登录页。
  Future<void> initialize() async {
    _stage = UploadStage.restoring;
    _notify();

    final session = await authRepository.restore();
    // 没有会话（例如上次没勾「保持登录」）时，用本地记住的用户名预填登录框；
    // 自动登录的场景也把用户名记下来，token 过期重新登录时同样能预填。
    final remembered = await authRepository.lastUsername();
    _lastUsername = session?.username ?? _lastUsername ?? remembered;
    _username = session?.username ?? _lastUsername;
    _stage = session == null ? UploadStage.login : UploadStage.drop;
    _notify();
  }

  // ---------- 登录 ----------
  Future<void> login(String username, String password) async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    _notify();

    final result = await authRepository.login(
      username,
      password,
      remember: _rememberMe,
    );

    _isLoading = false;
    if (result.isSuccess) {
      _username = result.data?.username ?? username;
      _lastUsername = _username;
      _error = null;
      // 会话过期后重新登录：草稿还在就直接回编辑页，否则回选择文件。
      _stage = _parsedFile == null ? UploadStage.drop : UploadStage.edit;
    } else {
      _error = result.message.isEmpty ? '登录失败' : result.message;
    }
    _notify();
  }

  void setRememberMe(bool value) {
    if (_rememberMe == value) return;
    _rememberMe = value;
    _notify();
  }

  Future<void> logout() async {
    _username = null;
    _publishedTitle = null;
    await authRepository.logout();
    _clearDraft();
    _stage = UploadStage.login;
    _notify();
  }

  /// 修改昵称 / 邮箱。成功返回 null，失败返回可直接展示的错误文案。
  Future<String?> updateProfile({
    required String nickname,
    required String email,
  }) async {
    final result = await authRepository.updateProfile(
      nickname: nickname,
      email: email,
    );
    if (!result.isSuccess) {
      return result.message.isEmpty ? '保存失败' : result.message;
    }
    _username = result.data?.username ?? _username;
    _notify();
    return null;
  }

  /// 自助改密。成功返回 null，失败返回后端文案（原密码错 / 强度不足等）。
  Future<String?> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final result = await authRepository.changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
    if (!result.isSuccess) {
      return result.message.isEmpty ? '修改失败' : result.message;
    }
    return null;
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    _notify();
  }

  /// 后端返回 401（token 过期 / 被顶号）：清本地会话回登录页，
  /// 但保留已解析的草稿，重新登录后可以接着发。
  Future<void> _handleSessionExpired() async {
    await authRepository.logout();
    _username = null;
    _stage = UploadStage.login;
    _error = '登录已过期，请重新登录';
    _notify();
  }

  /// 判断是否为「登录失效」。
  ///
  /// 实测后端有两种表现：
  /// - 业务错误统一走 HTTP 200 + body `{code: 401, message}`；
  /// - token 失效时管理接口直接 403 且**响应体为空**（Spring Security 默认行为）。
  /// 只把空响应体的 403 当登录失效，带 message 的 403 仍按业务错误展示。
  static bool _isSessionExpired(int code, String message) {
    if (code == 401) return true;
    return code == 403 && (message.isEmpty || message == 'HTTP 403');
  }

  // ---------- 拖入文件 ----------
  Future<void> onFilesDropped(List<DropItem> files) async {
    if (files.isEmpty) return;
    final item = files.first;
    try {
      final bytes = await item.readAsBytes();
      await _processFile(item.name, bytes);
    } catch (e) {
      _setError('读取文件失败：$e');
    }
  }

  // ---------- 点击选择 ----------
  Future<void> pickFile() async {
    if (_isLoading) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: FileConstants.supportedExtensions,
        dialogTitle: '选择 Markdown 文件',
      );
      if (file == null) return;

      _isLoading = true;
      _error = null;
      _notify();

      final bytes = await file.readAsBytes();
      await _processFile(file.name, bytes);
    } catch (e) {
      _isLoading = false;
      _setError('选择文件失败：$e');
    }
  }

  Future<void> _processFile(String name, Uint8List bytes) async {
    if (!FileParser.isSupported(name)) {
      _isLoading = false;
      _setError(
        '仅支持 ${FileConstants.supportedExtensions.map((e) => '.$e').join(' / ')} 文件',
      );
      return;
    }

    try {
      final parsed = await FileParser.parse(name, bytes);
      _parsedFile = parsed;
      _fileName = name;
      titleController.text = parsed.title;
      summaryController.text = parsed.summary ?? '';
      _status = ArticleStatus.published;
      _allowComment = true;
      _error = null;
      _isLoading = false;
      _stage = UploadStage.edit;
      _notify();
    } catch (e) {
      _isLoading = false;
      _setError('解析文件失败：$e');
    }
  }

  // ---------- 编辑 ----------
  void setStatus(ArticleStatus status) {
    if (_status == status) return;
    _status = status;
    _notify();
  }

  void setAllowComment(bool value) {
    if (_allowComment == value) return;
    _allowComment = value;
    _notify();
  }

  // ---------- 封面图 ----------
  /// 点击选择封面图：选中后立即上传，成功后把后端地址写进 coverImage。
  Future<void> pickCoverImage() async {
    if (_uploadingCover || isSubmitting) return;
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: FileConstants.imageExtensions,
        dialogTitle: '选择封面图',
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      await _uploadCover(file.name, bytes);
    } catch (e) {
      _setError('选择封面图失败：$e');
    }
  }

  /// 拖入封面图。
  Future<void> onCoverImageDropped(List<DropItem> files) async {
    if (files.isEmpty || _uploadingCover || isSubmitting) return;

    final item = files.first;
    if (!FileConstants.isImage(item.name)) {
      _setError('封面图仅支持 ${_imageHint()}');
      return;
    }

    try {
      final bytes = await item.readAsBytes();
      await _uploadCover(item.name, bytes);
    } catch (e) {
      _setError('读取封面图失败：$e');
    }
  }

  void clearCoverImage() {
    if (_coverImageUrl == null && _coverFileName == null) return;
    _coverImageUrl = null;
    _coverFileName = null;
    _notify();
  }

  Future<void> _uploadCover(String name, Uint8List bytes) async {
    if (!FileConstants.isImage(name)) {
      _setError('封面图仅支持 ${_imageHint()}');
      return;
    }
    if (bytes.length > FileConstants.maxImageSizeBytes) {
      _setError(
        '封面图不能超过 ${FileConstants.maxImageSizeBytes ~/ (1024 * 1024)} MB',
      );
      return;
    }

    _uploadingCover = true;
    _error = null;
    _notify();

    final result = await imageRepository.uploadCover(bytes, name);

    _uploadingCover = false;
    if (_isSessionExpired(result.code, result.message)) {
      await _handleSessionExpired();
      return;
    }
    if (result.isSuccess && result.data != null) {
      _coverImageUrl = result.data;
      _coverFileName = name;
      _error = null;
    } else {
      _error = result.message.isEmpty ? '封面图上传失败' : result.message;
    }
    _notify();
  }

  String _imageHint() =>
      FileConstants.imageExtensions.map((e) => '.$e').join(' / ');

  // ---------- 发布 ----------
  Future<bool> publish() async {
    if (isSubmitting) return false;

    final title = titleController.text.trim();
    if (title.isEmpty) {
      _setError('标题不能为空');
      return false;
    }
    if (_uploadingCover) {
      _setError('封面图还在上传，请稍候');
      return false;
    }
    if (_parsedFile == null) {
      _setError('尚未解析文件');
      return false;
    }

    _stage = UploadStage.submitting;
    _error = null;
    _notify();

    final summaryText = summaryController.text.trim();
    final article = Article(
      title: title,
      content: _parsedFile!.content,
      summary: summaryText.isEmpty ? null : summaryText,
      coverImage: _coverImageUrl,
      status: _status,
      allowComment: _allowComment,
    );

    final result = await articleRepository.save(article);

    if (result.isSuccess) {
      _publishedTitle = title;
      _stage = UploadStage.done;
      _notify();
      return true;
    }

    // 登录失效（401 业务码 / 空响应体的 403）直接回登录页，草稿保留。
    if (_isSessionExpired(result.code, result.message)) {
      await _handleSessionExpired();
      return false;
    }

    _stage = UploadStage.edit;
    _error = result.message.isEmpty ? '发布失败' : result.message;
    _notify();
    return false;
  }

  // ---------- 重置 ----------
  /// 放弃当前草稿，回到「选择文件」。
  void resetDraft() {
    _clearDraft();
    _stage = UploadStage.drop;
    _notify();
  }

  /// 编辑 / 完成阶段又拖入新文件：丢弃旧草稿，直接进入新文件的编辑页。
  Future<void> replaceDraft(List<DropItem> files) async {
    _publishedTitle = null;
    _clearDraft();
    await onFilesDropped(files);
  }

  /// 发布完成后「再发一篇」。
  void startOver() {
    _publishedTitle = null;
    _clearDraft();
    _stage = UploadStage.drop;
    _notify();
  }

  void _clearDraft() {
    _parsedFile = null;
    _fileName = null;
    titleController.clear();
    summaryController.clear();
    _status = ArticleStatus.published;
    _allowComment = true;
    _coverImageUrl = null;
    _coverFileName = null;
    _uploadingCover = false;
    _error = null;
  }

  void _setError(String message) {
    _error = message;
    _isLoading = false;
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    titleController.dispose();
    summaryController.dispose();
    super.dispose();
  }
}
