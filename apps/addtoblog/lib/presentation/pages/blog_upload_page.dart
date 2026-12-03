import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/utils/file_parser.dart';
import '../../core/window/app_window.dart';
import '../../data/repositories/article_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/image_repository.dart';
import '../components/account_chip.dart';
import '../components/account_dialog.dart';
import '../components/app_title_bar.dart';
import '../components/panel_heading.dart';
import '../panels/editor_panel.dart';
import '../panels/login_panel.dart';
import '../panels/restoring_panel.dart';
import '../panels/success_panel.dart';
import '../panels/upload_panel.dart';
import '../providers/blog_upload_provider.dart';

/// 页面外壳：自绘标题栏 + 内容区。
///
/// 紧凑态（登录 / 投放 / 完成）只保留当前任务需要的东西，
/// 编辑态展开成左右分栏；窗口尺寸由 `AppWindow` 按阶段切换。
class BlogUploadPage extends StatefulWidget {
  const BlogUploadPage({
    super.key,
    required this.authRepository,
    required this.articleRepository,
    required this.imageRepository,
    this.appWindow,
  });

  final AuthRepository authRepository;
  final ArticleRepository articleRepository;
  final ImageRepository imageRepository;

  /// 桌面窗口控制器；widget 测试中为 null，所有窗口调用自动跳过。
  final AppWindow? appWindow;

  @override
  State<BlogUploadPage> createState() => _BlogUploadPageState();
}

class _BlogUploadPageState extends State<BlogUploadPage> {
  late final BlogUploadProvider _provider;
  late final RawDropListener _globalDropListener = _handleGlobalDrop;
  UploadStage? _windowStage = UploadStage.restoring;

  @override
  void initState() {
    super.initState();
    _provider = BlogUploadProvider(
      authRepository: widget.authRepository,
      articleRepository: widget.articleRepository,
      imageRepository: widget.imageRepository,
    );
    _provider.addListener(_syncWindow);
    _provider.initialize();

    // 编辑态里拖入新的 Markdown 也能直接换稿，不必退回上一阶段。
    DesktopDrop.instance.init();
    DesktopDrop.instance.addRawDropEventListener(_globalDropListener);
  }

  @override
  void dispose() {
    _provider.removeListener(_syncWindow);
    DesktopDrop.instance.removeRawDropEventListener(_globalDropListener);
    _provider.dispose();
    super.dispose();
  }

  /// 阶段变化时切换窗口尺寸：紧凑小窗 ↔ 编辑大窗。
  void _syncWindow() {
    final stage = _provider.stage;
    if (stage == _windowStage) return;
    _windowStage = stage;

    final appWindow = widget.appWindow;
    if (appWindow == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      appWindow.applySize(_sizeForStage(stage));
    });
  }

  void _handleGlobalDrop(DropEvent event) {
    if (event is! DropDoneEvent || !mounted) return;

    final stage = _provider.stage;
    if (stage != UploadStage.edit && stage != UploadStage.done) return;

    for (final file in event.files) {
      if (FileParser.isSupported(file.name)) {
        _replaceDraft(file);
        return;
      }
    }
  }

  Future<void> _replaceDraft(DropItem item) async {
    if (_provider.stage == UploadStage.edit) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('替换当前草稿？'),
          content: const Text('当前编辑的标题、摘要和封面会被新文件替换。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('替换'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _provider.replaceDraft([item]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _provider,
      builder: (context, _) {
        final stage = _provider.stage;
        final showAccount =
            stage == UploadStage.drop ||
            stage == UploadStage.edit ||
            stage == UploadStage.submitting;

        return Scaffold(
          body: Column(
            children: [
              AppTitleBar(
                title: AppInfo.name,
                account: showAccount
                    ? ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: AccountChip(
                          username: _provider.displayName,
                          role: _provider.role,
                          onOpenAccount: () => showDialog<void>(
                            context: context,
                            builder: (_) => AccountDialog(provider: _provider),
                          ),
                          onLogout: () => _provider.logout(),
                        ),
                      )
                    : null,
                pinned: widget.appWindow?.pinned.value ?? true,
                onDragStart: () => widget.appWindow?.startDragging(),
                onTogglePin: () {
                  widget.appWindow?.togglePinned();
                  setState(() {});
                },
                onMinimize: () => widget.appWindow?.minimize(),
                onClose: () => widget.appWindow?.hideToTray(),
              ),
              const Divider(height: 1),
              Expanded(child: _buildStageBody(stage)),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStageBody(UploadStage stage) {
    return switch (stage) {
      UploadStage.restoring => const Center(child: RestoringPanel()),
      UploadStage.login => Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.lg,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.formMaxWidth,
            ),
            child: LoginPanel(
              busy: _provider.isLoading,
              error: _provider.error,
              initialUsername: _provider.lastUsername,
              rememberMe: _provider.rememberMe,
              onRememberChanged: _provider.setRememberMe,
              onDismissError: _provider.clearError,
              onSubmit: _provider.login,
            ),
          ),
        ),
      ),
      UploadStage.drop => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: UploadPanel(
          busy: _provider.isLoading,
          onPick: _provider.pickFile,
          onFilesDropped: _provider.onFilesDropped,
          error: _provider.error,
          onDismissError: _provider.clearError,
        ),
      ),
      UploadStage.edit || UploadStage.submitting => _buildEditor(),
      UploadStage.done => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: SuccessPanel(
          title: _provider.publishedTitle,
          onAgain: _provider.startOver,
          onLogout: _provider.logout,
        ),
      ),
    };
  }

  Widget _buildEditor() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppLayout.contentMaxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PanelHeading(
                title: '预览并发布',
                subtitle: _provider.fileName,
                actions: [
                  TextButton(
                    onPressed: _provider.isSubmitting
                        ? null
                        : _provider.resetDraft,
                    child: const Text('重新选择'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Expanded(
                child: EditorPanel(
                  fileName: _provider.fileName,
                  content: _provider.parsedFile?.content ?? '',
                  titleController: _provider.titleController,
                  summaryController: _provider.summaryController,
                  status: _provider.status,
                  allowComment: _provider.allowComment,
                  submitting: _provider.isSubmitting,
                  error: _provider.error,
                  onDismissError: _provider.clearError,
                  onStatusChanged: _provider.setStatus,
                  onAllowCommentChanged: _provider.setAllowComment,
                  coverImageUrl: _provider.coverImagePreviewUrl,
                  coverFileName: _provider.coverFileName,
                  uploadingCover: _provider.isUploadingCover,
                  onPickCover: _provider.pickCoverImage,
                  onCoverDropped: _provider.onCoverImageDropped,
                  onClearCover: _provider.clearCoverImage,
                  onPublish: () => _provider.publish(),
                  onCancel: _provider.resetDraft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Size _sizeForStage(UploadStage stage) => switch (stage) {
  UploadStage.restoring => AppWindow.restoringSize,
  UploadStage.login => AppWindow.loginSize,
  UploadStage.drop => AppWindow.compactSize,
  UploadStage.edit || UploadStage.submitting => AppWindow.expandedSize,
  UploadStage.done => AppWindow.doneSize,
};
