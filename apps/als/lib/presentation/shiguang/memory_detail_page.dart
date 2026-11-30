import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/storage/token_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/image_compress.dart';
import '../../core/utils/image_pick.dart';
import '../../core/utils/labels.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/idea_service.dart';
import '../../data/services/memory_service.dart';
import '../../state/auth_state.dart';
import '../../state/pin_state.dart';
import 'widgets/authed_image.dart';
import 'public_article_detail_page.dart';
import '../widgets/states.dart';

/// 本地乐观消息（服务端落库前的过渡展示；刷新详情后以服务端历史为准）。
class _Extra {
  const _Extra.userText(this.content) : isUser = true, imgUrl = null;
  const _Extra.userImage(this.imgUrl) : isUser = true, content = null;
  const _Extra.aiReply(this.content) : isUser = false, imgUrl = null;

  final bool isUser;
  final String? content;
  final String? imgUrl;
}

/// 记忆详情 —— 对话为主视图（对齐 Android ChatFragment）：
/// 照片/标题头部 → 对话（打字机、输入中指示、验证码窗口）→ 凝聚 → 日记 → 闪光点。
///
/// 封存记忆由入口先过 PIN 门；privacy=2 的请求带解锁头。
class MemoryDetailPage extends StatefulWidget {
  const MemoryDetailPage({
    super.key,
    required this.memoryId,
    this.freshPhoto = false,
  });

  final int memoryId;

  /// 刚上传的照片记忆直达：加载后聚焦对话输入框。
  final bool freshPhoto;

  @override
  State<MemoryDetailPage> createState() => _MemoryDetailPageState();
}

class _MemoryDetailPageState extends State<MemoryDetailPage> {
  late final MemoryService _memoryService;
  late final IdeaService _ideaService;
  late final TokenStore _tokenStore;

  MemoryDetail? _detail;
  List<MemoryInsight> _insights = [];
  bool _loading = true;
  String? _error;

  // 对话
  final _chatController = TextEditingController();
  final _chatScroll = ScrollController();
  bool _sending = false; // 网络在途
  String? _opening;
  List<RecallItem>? _lastRecalls;
  final List<_Extra> _extras = [];

  // 打字机（AI 回复逐字显现）
  Timer? _typeTimer;
  String? _typingFull; // 正在打字的完整回复
  String _typed = '';

  @override
  void initState() {
    super.initState();
    _memoryService = MemoryService(context.read<ApiClient>());
    _ideaService = IdeaService(context.read<ApiClient>());
    _tokenStore = context.read<TokenStore>();
    _load();
  }

  @override
  void dispose() {
    _typeTimer?.cancel();
    _chatController.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  bool get _sealed => _detail?.note.privacy == 2;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await _memoryService.detail(
        widget.memoryId,
        sealed: _sealed,
      );
      final insights = await _memoryService.insights(
        widget.memoryId,
        sealed: _sealed,
      );
      setState(() {
        _detail = detail;
        _insights = insights;
        _extras.clear(); // 服务端历史已包含刚发的消息
        _loading = false;
      });
      // 空对话时取开场白（留白哲学：只铺一次，不追问）
      if (detail.messages.isEmpty && _opening == null) {
        try {
          _opening = await _memoryService.aiOpening(
            widget.memoryId,
            sealed: _sealed,
          );
          if (mounted) setState(() {});
        } on ApiException {
          // 开场白失败不打断详情
        }
      }
      _scrollChatToBottom();
    } on ApiException catch (e) {
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  // ---------------------------------------------------------------------------
  // 发送文字（验证码前置 + 免验证窗口，对齐 Android）
  // ---------------------------------------------------------------------------

  Future<void> _sendChat() async {
    final content = _chatController.text.trim();
    if (content.isEmpty || _sending || _typingFull != null) return;
    // 验证码免验证窗口内直发；否则先弹验证码
    if (await _tokenStore.isCaptchaFree()) {
      _chatController.clear();
      _sendText(content);
    } else {
      await _requireCaptchaThenSend(content);
    }
  }

  /// 弹验证码（图片可点击刷新），确认后带着验证码发送。
  Future<void> _requireCaptchaThenSend(String content) async {
    try {
      final first = await _memoryService.captcha();
      if (!mounted) return;
      final result = await showDialog<({String key, String code})>(
        context: context,
        barrierDismissible: true,
        builder: (_) =>
            _CaptchaDialog(initial: first, loader: _memoryService.captcha),
      );
      if (result == null || result.code.isEmpty) {
        _chatController.text = content; // 用户取消：还回输入框
        return;
      }
      _chatController.clear();
      _sendText(content, captchaKey: result.key, captchaCode: result.code);
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
      _chatController.text = content;
    }
  }

  Future<void> _sendText(
    String content, {
    String? captchaKey,
    String? captchaCode,
  }) async {
    setState(() {
      _sending = true;
      _extras.add(_Extra.userText(content));
    });
    _scrollChatToBottom();
    try {
      final reply = await _memoryService.chatSend(
        widget.memoryId,
        content,
        captchaKey: captchaKey,
        captchaCode: captchaCode,
        sealed: _sealed,
      );
      await _tokenStore.markCaptchaFree(); // 成功 → 10 分钟免验证（对齐 Android）
      setState(() {
        _sending = false;
        _lastRecalls = reply.relatedMemories;
      });
      _startTypewriter(reply.reply ?? '');
    } on ApiException catch (e) {
      setState(() {
        _sending = false;
        if (_extras.isNotEmpty && _extras.last.isUser) _extras.removeLast();
        _chatController.text = content; // 还回输入框
      });
      if (e.code == 400 && e.message.contains('验证码')) {
        // 验证码错误：清窗口、提示并重新弹窗（原内容重发）
        await _tokenStore.clearCaptchaFree();
        if (mounted) {
          showAppMessage(context, e.message);
          await _requireCaptchaThenSend(content);
        }
      } else if (mounted) {
        showAppMessage(context, e.message);
      }
    }
  }

  /// 打字机：逐字显现 AI 回复（30ms/1-2 字，对齐 Android），完成后落入消息列表。
  void _startTypewriter(String full) {
    if (full.isEmpty) {
      _reloadMessages();
      return;
    }
    var i = 0;
    setState(() {
      _typingFull = full;
      _typed = '';
    });
    _scrollChatToBottom();
    _typeTimer?.cancel();
    _typeTimer = Timer.periodic(const Duration(milliseconds: 24), (timer) {
      i = (i + (i % 3 == 0 ? 2 : 1)).clamp(0, full.length);
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _typed = full.substring(0, i));
      _scrollChatToBottom();
      if (i >= full.length) {
        timer.cancel();
        _typeTimer = null;
        setState(() {
          _extras.add(_Extra.aiReply(full));
          _typingFull = null;
          _typed = '';
        });
      }
    });
  }

  // ---------------------------------------------------------------------------
  // 发送图片（AI 安静存档；刷新历史以拿到图片描述）
  // ---------------------------------------------------------------------------

  Future<void> _sendImage() async {
    if (_sending || _typingFull != null) return;
    final picked = await pickUploadImage(context);
    if (picked == null || !mounted) return;
    setState(() => _sending = true);
    try {
      final raw = await picked.file.readAsBytes();
      final bytes = picked.precompressed ? raw : compressForUpload(raw);
      final msg = await _memoryService.chatImage(
        widget.memoryId,
        bytes,
        picked.file.name,
        sealed: _sealed,
      );
      setState(() {
        _extras.add(_Extra.userImage(msg.imgUrl));
        _sending = false;
      });
      _scrollChatToBottom();
      await _reloadMessages(); // 服务端会补一条 AI 的图片描述
    } on ApiException catch (e) {
      setState(() => _sending = false);
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<void> _reloadMessages() async {
    try {
      final detail = await _memoryService.detail(
        widget.memoryId,
        sealed: _sealed,
      );
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _extras.clear();
      });
      _scrollChatToBottom();
    } on ApiException {
      // 静默：消息刷新失败不打断
    }
  }

  void _scrollChatToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_chatScroll.hasClients) {
        _chatScroll.animateTo(
          _chatScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // 凝聚 / 凝聚并发布 / 编辑 / 隐私 / 废弃
  // ---------------------------------------------------------------------------

  /// 凝聚（可选自定义标题），返回是否成功。
  Future<bool> _condense({String? customTitle}) async {
    try {
      await _memoryService.condense(
        widget.memoryId,
        customTitle: customTitle,
        sealed: _sealed,
      );
      await _load();
      return true;
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
      return false;
    }
  }

  Future<void> _condenseAction() async {
    final titleController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('凝聚成日记'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '把这段对话和照片凝成一篇私密日记。无升华、无说教，保留真实的细碎。',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(hintText: '自定义标题（可留空）'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('凝聚'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    showAppMessage(context, '正在凝聚，稍等片刻…');
    final ok = await _condense(customTitle: titleController.text.trim());
    if (ok && mounted) showAppMessage(context, '已成念');
  }

  /// 对齐 Android ChatFragment.doPublish：凝聚 → 立即发布到博客。
  Future<void> _condenseAndPublish() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('凝聚并发布？'),
        content: const Text(
          '先凝聚成日记，然后立即发布为博客公开文章，所有人可见。',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('凝聚并发布'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    showAppMessage(context, '正在凝聚…');
    final ok = await _condense();
    if (!ok || !mounted) return;
    try {
      final articleId = await _memoryService.publish(widget.memoryId);
      if (!mounted) return;
      if (articleId == null) {
        showAppMessage(context, '发布完成');
        return;
      }
      // 发布成功给一个直达入口，闭合「记忆 → 文章」链路。
      final navigator = Navigator.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('已发布到博客（文章 #$articleId）'),
            action: SnackBarAction(
              label: '去阅读',
              onPressed: () => navigator.push(
                MaterialPageRoute(
                  builder: (_) => PublicArticleDetailPage(articleId: articleId),
                ),
              ),
            ),
          ),
        );
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<void> _edit() async {
    final note = _detail!.note;
    final titleController = TextEditingController(text: note.autoTitle);
    final diaryController = TextEditingController(text: note.finalDiary);
    final emotionsController = TextEditingController(
      text: note.emotionList.join(', '),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('编辑记忆'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(hintText: '标题'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: emotionsController,
                decoration: const InputDecoration(hintText: '情绪标签（逗号分隔）'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: diaryController,
                maxLines: 6,
                decoration: const InputDecoration(hintText: '日记正文'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _memoryService.update(
        memoryId: widget.memoryId,
        autoTitle: titleController.text.trim(),
        emotions: emotionsController.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        finalDiary: diaryController.text,
      );
      await _load();
      if (mounted) showAppMessage(context, '已保存');
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  /// 隐私切换。设公开必须二次确认（红线：会立即投影为博客公开文章）。
  Future<void> _changePrivacy(int target) async {
    final pin = context.read<PinState>();
    final note = _detail!.note;
    if (target == note.privacy) return;

    if (target == 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('设为公开？'),
          content: const Text(
            '会立即发布到博客公开列表，所有人可见；\n改回私密/封存会立即下架。',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('我知道，公开'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    if (target == 2 && !(pin.status?.hasPin ?? false)) {
      if (mounted) showAppMessage(context, '请先在「我的」里设置封存 PIN，否则封存后无法再查看');
      return;
    }
    try {
      await _memoryService.setPrivacy(widget.memoryId, target);
      await _load();
      if (mounted) {
        showAppMessage(context, switch (target) {
          0 => '已公开，并发布到博客',
          2 => '已封存，下次查看需要 PIN',
          _ => '已设为私密',
        });
      }
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<void> _abandon() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('废弃这条记忆？'),
        content: const Text(
          '废弃后不再出现在时光轴，AI 永不召回。',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('废弃'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _memoryService.abandon(widget.memoryId);
      if (mounted) {
        showAppMessage(context, '已废弃');
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  // ---------------------------------------------------------------------------
  // 闪光点
  // ---------------------------------------------------------------------------

  Future<void> _addInsight() async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('记一个闪光点'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          maxLength: 200,
          autofocus: true,
          decoration: const InputDecoration(hintText: '一闪而过的念头…'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('收藏'),
          ),
        ],
      ),
    );
    final content = controller.text.trim();
    if (confirmed != true || content.isEmpty || !mounted) return;
    try {
      await _memoryService.insightAdd(
        widget.memoryId,
        content,
        sealed: _sealed,
      );
      final list = await _memoryService.insights(
        widget.memoryId,
        sealed: _sealed,
      );
      setState(() => _insights = list);
      if (mounted) showAppMessage(context, '已收藏为闪光点');
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  Future<void> _upgradeInsight(MemoryInsight insight) async {
    try {
      final idea = await _ideaService.fromInsight(insight.id);
      if (mounted) {
        showAppMessage(
          context,
          '已升级为想法（${idea.stateName ?? idea.state}），去念生看看吧',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final pin = context.watch<PinState>();
    final sealedToken = _sealed ? pin.sealedToken : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('记忆'),
        actions: [
          IconButton(
            tooltip: '编辑',
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: _loading || _error != null ? null : _edit,
          ),
          IconButton(
            tooltip: '废弃',
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: _loading || _error != null ? null : _abandon,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: _buildBody(auth.token, sealedToken),
    );
  }

  Widget _buildBody(String? jwt, String? sealedToken) {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) {
      return LoadStateView(loading: false, error: _error, onRetry: _load);
    }
    final note = _detail!.note;
    final wide = MediaQuery.of(context).size.width >= 900;

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: wide ? 760 : double.infinity),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            _buildHeader(note, jwt, sealedToken),
            const SizedBox(height: AppSpacing.lg),
            // 对话是主体（照片记忆进来第一步就是聊）
            _buildChat(jwt, sealedToken),
            const SizedBox(height: AppSpacing.lg),
            _buildCondenseRow(),
            const SizedBox(height: AppSpacing.xl),
            _buildDiary(note),
            const SizedBox(height: AppSpacing.xl),
            _buildInsights(),
            const SizedBox(height: AppSpacing.xxxl),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(MemoryNote note, String? jwt, String? sealedToken) {
    final cover = (note.coverThumb?.isNotEmpty ?? false)
        ? note.coverThumb!
        : (note.coverPhoto ?? '');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cover.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: SizedBox(
              width: double.infinity,
              height: 160,
              child: AuthedImage(
                url: cover,
                token: jwt,
                sealedToken: sealedToken,
                fit: BoxFit.cover,
              ),
            ),
          ),
        if (cover.isNotEmpty) const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                note.autoTitle?.isNotEmpty == true ? note.autoTitle! : '（无标题）',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            _PrivacyMenu(current: note.privacy, onChanged: _changePrivacy),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _MiniBadge(
              text: kindLabel(note.kind),
              color: AppColors.textSecondary,
            ),
            _MiniBadge(
              text: statusLabel(note.status),
              color: statusColor(note.status),
            ),
            for (final e in note.emotionList)
              _MiniBadge(text: e, color: emotionColor(e)),
            Text(
              formatDateTime(note.finishTime ?? note.createTime),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCondenseRow() {
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        OutlinedButton.icon(
          onPressed: _condenseAction,
          icon: const Icon(Icons.auto_stories_outlined, size: 16),
          label: const Text('凝聚日记'),
        ),
        ElevatedButton.icon(
          onPressed: _condenseAndPublish,
          icon: const Icon(Icons.publish_outlined, size: 16),
          label: const Text('凝聚并发布'),
        ),
      ],
    );
  }

  Widget _buildDiary(MemoryNote note) {
    final diary = note.finalDiary;
    final empty = diary == null || diary.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('日记', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (empty)
          Text(
            note.status == 3 ? '日记是空的。' : '还没凝聚成日记。聊一聊，或点上面的「凝聚日记」。',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          SelectableText(diary, style: Theme.of(context).textTheme.bodyLarge),
      ],
    );
  }

  Widget _buildInsights() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('闪光点', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '${_insights.length} 个',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: _addInsight,
              icon: const Icon(Icons.add, size: 16),
              label: const Text('收藏一个'),
            ),
          ],
        ),
        if (_insights.isEmpty)
          Text(
            '对话里值得留下的瞬间，可以收藏为闪光点，还能升级成念生的想法。',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          for (final insight in _insights)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        insight.source == 1
                            ? Icons.auto_awesome
                            : Icons.front_hand_outlined,
                        size: 14,
                        color: emotionColor(insight.emotion ?? ''),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          insight.content ?? '',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      IconButton(
                        tooltip: '升级为想法',
                        icon: const Icon(
                          Icons.emoji_objects_outlined,
                          size: 18,
                        ),
                        onPressed: () => _upgradeInsight(insight),
                      ),
                      IconButton(
                        tooltip: '删除',
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () async {
                          try {
                            await _memoryService.insightDelete(insight.id);
                            setState(() => _insights.remove(insight));
                          } on ApiException catch (e) {
                            if (mounted) showAppMessage(context, e.message);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildChat(String? jwt, String? sealedToken) {
    final messages = _detail?.messages ?? const <MemoryMessage>[];
    final showOpening =
        messages.isEmpty &&
        _extras.isEmpty &&
        _typingFull == null &&
        _opening != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('对话', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        if (showOpening)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              _opening!,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        for (final m in messages)
          _ChatBubble(message: m, jwt: jwt, sealedToken: sealedToken),
        // 本地乐观消息（刷新后并入服务端历史）
        for (final extra in _extras)
          if (extra.imgUrl != null)
            _ChatBubble(
              message: const MemoryMessage(id: -1, msgType: 3),
              jwt: jwt,
              sealedToken: sealedToken,
              extraImgUrl: extra.imgUrl,
            )
          else
            _ChatBubble(
              message: MemoryMessage(
                id: -1,
                msgType: extra.isUser ? 1 : 2,
                content: extra.content,
              ),
              jwt: jwt,
              sealedToken: sealedToken,
            ),
        // 打字中的 AI 气泡
        if (_typingFull != null)
          _ChatBubble(
            message: MemoryMessage(id: -1, msgType: 2, content: _typed),
            jwt: jwt,
            sealedToken: sealedToken,
          )
        else if (_sending)
          const _TypingBubble(),
        if (_lastRecalls?.isNotEmpty == true)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.sm,
              bottom: AppSpacing.sm,
            ),
            child: Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                const _MiniBadge(text: '想起来了', color: AppColors.primaryStrong),
                for (final r in _lastRecalls!.take(3))
                  Tooltip(
                    message: r.snippet ?? '',
                    child: _MiniBadge(
                      text: r.title ?? '记忆#${r.memoryId}',
                      color: AppColors.info,
                    ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            color: AppColors.elevated,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatController,
                  minLines: 1,
                  maxLines: 4,
                  autofocus: widget.freshPhoto,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendChat(),
                  decoration: const InputDecoration(
                    hintText: '说点什么，或者只发一张照片…',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              IconButton(
                tooltip: '只发照片',
                onPressed: _sending || _typingFull != null ? null : _sendImage,
                icon: const Icon(Icons.image_outlined, size: 20),
              ),
              IconButton(
                tooltip: '发送',
                onPressed: _sending || _typingFull != null ? null : _sendChat,
                icon: _sending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.send_outlined,
                        size: 20,
                        color: AppColors.primaryStrong,
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 「拾光正在输入…」指示气泡（网络在途时显示）。
class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          color: AppColors.elevated,
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('拾光正在输入…', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// 可刷新的验证码对话框（点击图片换一张，对齐 Android）。
class _CaptchaDialog extends StatefulWidget {
  const _CaptchaDialog({required this.initial, required this.loader});

  final Captcha initial;
  final Future<Captcha> Function() loader;

  @override
  State<_CaptchaDialog> createState() => _CaptchaDialogState();
}

class _CaptchaDialogState extends State<_CaptchaDialog> {
  late Captcha _captcha;
  bool _loading = false;
  final _codeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _captcha = widget.initial;
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final next = await widget.loader();
      if (mounted) setState(() => _captcha = next);
    } on ApiException {
      // 刷新失败保留旧图
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _confirm() {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      showAppMessage(context, '请输入验证码');
      return;
    }
    Navigator.pop(context, (key: _captcha.key, code: code));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('输入验证码'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: _refresh,
            child: Container(
              height: 48,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.button),
                border: Border.all(color: AppColors.border),
                color: AppColors.surface,
              ),
              child: _loading
                  ? const Center(
                      child: SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  // CaptchaUtil 返回完整 base64 data URL（原生平台 Image.network 不支持）
                  : _captcha.image.startsWith('data:')
                  ? Image.memory(
                      base64Decode(
                        _captcha.image.substring(
                          _captcha.image.indexOf(',') + 1,
                        ),
                      ),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 20,
                          color: AppColors.textMuted,
                        ),
                      ),
                    )
                  : Image.network(
                      _captcha.image,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(
                          Icons.broken_image_outlined,
                          size: 20,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text('点击图片可刷新验证码', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _codeController,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: '不区分大小写'),
            onSubmitted: (_) => _confirm(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(onPressed: _confirm, child: const Text('确定')),
      ],
    );
  }
}

class _PrivacyMenu extends StatelessWidget {
  const _PrivacyMenu({required this.current, required this.onChanged});

  final int current;
  final void Function(int) onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      initialValue: current,
      tooltip: '隐私',
      onSelected: onChanged,
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(privacyIcon(current), size: 16, color: privacyColor(current)),
          const SizedBox(width: 4),
          Text(
            privacyLabel(current),
            style: TextStyle(fontSize: 13, color: privacyColor(current)),
          ),
          const Icon(Icons.expand_more, size: 16, color: AppColors.textMuted),
        ],
      ),
      itemBuilder: (context) => const [
        PopupMenuItem(value: 1, child: Text('私密 · 只有自己')),
        PopupMenuItem(value: 0, child: Text('公开 · 会立即发布到博客')),
        PopupMenuItem(value: 2, child: Text('封存 · 需要 PIN 解锁')),
      ],
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.code),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, color: color, height: 1.4),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    required this.jwt,
    required this.sealedToken,
    this.extraImgUrl,
  });

  final MemoryMessage message;
  final String? jwt;
  final String? sealedToken;

  /// 乐观图片消息：上传响应里的 imgUrl（历史刷新后走 message.imgUrl）。
  final String? extraImgUrl;

  @override
  Widget build(BuildContext context) {
    final alignRight = message.isUser || message.isImage;
    final imgUrl = extraImgUrl ?? message.imgUrl;
    return Align(
      alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        constraints: const BoxConstraints(maxWidth: 480),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          color: alignRight ? AppColors.primarySoft : AppColors.elevated,
          border: Border.all(
            color: alignRight ? AppColors.primaryMedium : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.isImage && imgUrl?.isNotEmpty == true)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.button),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 320,
                    maxHeight: 240,
                  ),
                  child: AuthedImage(
                    url: imgUrl!,
                    token: jwt,
                    sealedToken: sealedToken,
                    fit: BoxFit.contain,
                  ),
                ),
              )
            else if (message.content?.isNotEmpty == true)
              SelectableText(
                message.content!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
          ],
        ),
      ),
    );
  }
}
