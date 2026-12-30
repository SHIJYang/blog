import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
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
import 'widgets/chat_widgets.dart';
import 'widgets/persona_picker_sheet.dart';
import 'widgets/privacy_menu.dart';
import 'widgets/sediment_badge.dart';
import 'public_article_detail_page.dart';
import '../widgets/dawn/dawn_widgets.dart';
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
/// 照片/标题头部 → 对话（打字机、输入中指示）→ 凝聚 → 日记 → 闪光点。
///
/// 封存记忆由入口先过 PIN 门；privacy=2 的请求带解锁头。
class MemoryDetailPage extends StatefulWidget {
  const MemoryDetailPage({
    super.key,
    required this.memoryId,
    this.freshPhoto = false,
    this.firstMessage,
  });

  final int memoryId;

  /// 刚上传的照片记忆直达：加载后聚焦对话输入框。
  final bool freshPhoto;

  /// 从首页开启对话时写下的第一句：加载后自动作为对话首条消息发送。
  final String? firstMessage;

  @override
  State<MemoryDetailPage> createState() => _MemoryDetailPageState();
}

class _MemoryDetailPageState extends State<MemoryDetailPage> {
  late final MemoryService _memoryService;
  late final IdeaService _ideaService;

  MemoryDetail? _detail;
  List<MemoryInsight> _insights = [];
  int? _articleId; // 公开记忆已投影的博客文章 id（用于「查看公开文章」）
  bool _loading = true;
  String? _error;
  bool _sedimentPulse = false;

  // 对话
  final _chatController = TextEditingController();
  final _chatScroll = ScrollController();
  bool _sending = false; // 网络在途
  bool _autoSent = false; // 首页带来的第一句只自动发一次
  String? _opening;
  List<RecallItem>? _lastRecalls;
  List<String> _lastTools = const [];
  final List<_Extra> _extras = [];

  // SSE 流式回复：非空表示正在接收/展示 AI 文本增量
  String? _streamingReply;

  @override
  void initState() {
    super.initState();
    _memoryService = MemoryService(context.read<ApiClient>());
    _ideaService = IdeaService(context.read<ApiClient>());
    _load();
  }

  @override
  void dispose() {
    _chatController.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  /// 详情未加载时无法判断是否封存，先带上解锁令牌（无令牌时 ApiClient 不会加头）；
  /// 否则封存记忆首次进入会因缺 X-Sealed-Token 被 403。
  bool get _sealed => _detail?.note.privacy == 2 || _detail == null;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait<Object>([
        _memoryService.detail(widget.memoryId, sealed: _sealed),
        _memoryService.insights(widget.memoryId, sealed: _sealed),
      ]);
      final detail = results[0] as MemoryDetail;
      final insights = results[1] as List<MemoryInsight>;
      // 公开记忆已投影为博客文章：拿到 articleId 以提供直达阅读入口
      int? articleId;
      if (detail.note.privacy == 0) {
        try {
          articleId = await _memoryService.publishStatus(widget.memoryId);
        } on ApiException {
          articleId = null; // 查询失败不影响详情
        }
      }
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _insights = insights;
        _articleId = articleId;
        _extras.clear(); // 服务端历史已包含刚发的消息
        _loading = false;
      });
      // 首页开启对话：把第一句记为对话首条消息（只发一次），已有首句就不再取开场白
      if (widget.firstMessage != null && !_autoSent && detail.messages.isEmpty) {
        _autoSent = true;
        _sendText(widget.firstMessage!);
        return;
      }
      // 空对话时取开场白（留白哲学：只铺一次，不追问）
      if (detail.messages.isEmpty && _opening == null && widget.firstMessage == null) {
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
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  // ---------------------------------------------------------------------------
  // 发送文字
  // ---------------------------------------------------------------------------

  Future<void> _sendText(String content) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _streamingReply = null;
      _lastTools = const [];
      _lastRecalls = null;
      _extras.add(_Extra.userText(content));
    });
    _scrollChatToBottom();
    try {
      final reply = await _memoryService.chatSendStream(
        widget.memoryId,
        content,
        sealed: _sealed,
        onDelta: (delta) {
          if (!mounted || delta.isEmpty) return;
          setState(() {
            _streamingReply = (_streamingReply ?? '') + delta;
          });
          _scrollChatToBottom();
        },
        onTool: (name, ok) {
          if (!mounted || !ok || name.isEmpty) return;
          setState(() {
            if (!_lastTools.contains(name)) {
              _lastTools = [..._lastTools, name];
            }
          });
        },
      );
      if (!mounted) return;
      final full = reply.reply ?? '';
      setState(() {
        _sending = false;
        _streamingReply = null;
        _lastRecalls = reply.relatedMemories;
        _lastTools = reply.toolsUsed;
        if (full.isNotEmpty) {
          _extras.add(_Extra.aiReply(full));
        }
      });
      _scrollChatToBottom();
      if (full.isEmpty) await _reloadMessages();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _streamingReply = null;
        if (_extras.isNotEmpty && _extras.last.isUser) _extras.removeLast();
        _chatController.text = content; // 还回输入框
      });
      showAppMessage(context, '${e.message}（内容已放回输入框）');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _streamingReply = null;
        if (_extras.isNotEmpty && _extras.last.isUser) _extras.removeLast();
        _chatController.text = content;
      });
      showAppMessage(context, '发送失败，请稍后重试（内容已放回输入框）');
    }
  }

  // ---------------------------------------------------------------------------
  // 发送图片（AI 安静存档；刷新历史以拿到图片描述）
  // ---------------------------------------------------------------------------

  Future<void> _sendImage() async {
    if (_sending) return;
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

  String _toolLabel(String name) {
    switch (name) {
      case 'search_memories':
        return '记忆';
      case 'list_recent_memories':
        return '近期记忆';
      case 'search_ideas':
        return '想法';
      default:
        return name;
    }
  }

  /// 快捷切换 AI 性格人设（与「我的 → 拾光性格」同一份用户设置）
  Future<void> _pickPersona() async {
    final next = await showPersonaPickerSheet(context);
    if (next == null || !mounted) return;
    showAppMessage(context, '已切换为「${next.active?.name ?? next.activeCode}」');
  }

  /// 点开 AI 召回的旧记忆；返回后刷新当前对话（期间可能又产生了消息）。
  Future<void> _openRecalled(RecallItem item) async {
    if (item.memoryId == widget.memoryId) return; // 就是当前这条，无需再开一层
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MemoryDetailPage(memoryId: item.memoryId),
      ),
    );
    if (mounted) _reloadMessages();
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
      if (mounted) {
        setState(() => _sedimentPulse = true);
        Future<void>.delayed(const Duration(milliseconds: 1200), () {
          if (mounted) setState(() => _sedimentPulse = false);
        });
      }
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
      final articleId = await _memoryService.publish(widget.memoryId, sealed: _sealed);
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
        sealed: _sealed,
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
    if (target == 2) {
      // 先刷新 PIN 状态：登录/切换账号后 PinState 可能还没同步过
      await pin.refresh();
      if (!mounted) return;
      if (!(pin.status?.hasPin ?? false)) {
        showAppMessage(context, '请先在「我的」里设置封存 PIN，否则封存后无法再查看');
        return;
      }
    }
    try {
      await _memoryService.setPrivacy(widget.memoryId, target, sealed: _sealed);
      if (!mounted) return;
      if (target == 2) {
        // 封存后若当前没有有效解锁令牌，详情接口会 403：直接回上一页，不硬刷
        showAppMessage(context, '已封存，下次查看需要 PIN');
        if (!(pin.status?.unlocked ?? false)) {
          Navigator.of(context).pop();
          return;
        }
      }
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
            tooltip: 'AI 性格',
            icon: const Icon(Icons.auto_awesome_outlined, size: 20),
            onPressed: _loading || _error != null ? null : _pickPersona,
          ),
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
            if (_sedimentPulse) ...[
              _SedimentRipple(level: note.sedimentLevel),
              const SizedBox(height: AppSpacing.sm),
            ],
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
            PrivacyMenu(current: note.privacy, onChanged: _changePrivacy),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            MiniBadge(
              text: kindLabel(note.kind),
              color: AppColors.textSecondary,
            ),
            MiniBadge(
              text: statusLabel(note.status),
              color: statusColor(note.status),
            ),
            if (note.sedimentLevel > 0)
              SedimentBadge(level: note.sedimentLevel),
            for (final e in note.emotionList)
              MiniBadge(text: e, color: emotionColor(e)),
            Text(
              formatDateTime(note.finishTime ?? note.createTime),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        if (_articleId != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      PublicArticleDetailPage(articleId: _articleId!),
                ),
              ),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('查看公开文章'),
            ),
          ),
      ],
    );
  }

  Widget _buildCondenseRow() {
    final note = _detail?.note;
    final canDraft = note != null &&
        note.status == 3 &&
        note.privacy != 0 &&
        (note.finalDiary?.trim().isNotEmpty ?? false);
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
        if (canDraft)
          OutlinedButton.icon(
            onPressed: _toDraft,
            icon: const Icon(Icons.post_add_outlined, size: 16),
            label: const Text('转为博客草稿'),
          ),
      ],
    );
  }

  /// 私念转公文：AI 把私密日记提炼成公开稿，落为博客草稿（status=0），不改变记忆隐私。
  Future<void> _toDraft() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('转为博客草稿？'),
        content: const Text(
          'AI 会把这篇私密日记提炼成可公开发表的稿子，存为博客草稿（不会自动发布，也不会改变记忆的隐私状态）。你可以在博客后台继续编辑并发布。',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('生成草稿'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    showAppMessage(context, 'AI 正在提炼公开稿…');
    try {
      final result = await _memoryService.toDraft(widget.memoryId);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(result.created ? '已存为博客草稿' : '草稿已更新'),
          content: Text(
            '《${result.title ?? '未命名'}》\n\n可在博客后台编辑并发布；重复点击只会更新同一篇草稿。',
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('知道了'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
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
        _streamingReply == null &&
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
          ChatBubble(message: m, jwt: jwt, sealedToken: sealedToken),
        // 本地乐观消息（刷新后并入服务端历史）
        for (final extra in _extras)
          if (extra.imgUrl != null)
            ChatBubble(
              message: const MemoryMessage(id: -1, msgType: 3),
              jwt: jwt,
              sealedToken: sealedToken,
              extraImgUrl: extra.imgUrl,
            )
          else
            ChatBubble(
              message: MemoryMessage(
                id: -1,
                msgType: extra.isUser ? 1 : 2,
                content: extra.content,
              ),
              jwt: jwt,
              sealedToken: sealedToken,
            ),
        // 流式回复中的 AI 气泡（首字到达前先显示 DawnUI Newton Dots）
        if (_streamingReply != null)
          ChatBubble(
            message: MemoryMessage(
              id: -1,
              msgType: 2,
              content: '${_streamingReply ?? ''}▍',
            ),
            jwt: jwt,
            sealedToken: sealedToken,
          )
        else if (_sending)
          const TypingBubble(),
        if (_lastTools.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.sm,
              bottom: AppSpacing.xs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final tool in _lastTools)
                  DawnToolCallTile(
                    name: tool,
                    detail: _toolLabel(tool),
                    label: _toolLabel(tool),
                  ),
              ],
            ),
          ),
        if (_lastRecalls?.isNotEmpty == true)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.sm,
              bottom: AppSpacing.sm,
            ),
            child: DawnMemoryChips(
              label: '想起',
              items: _lastRecalls!
                  .take(3)
                  .map(
                    (r) => DawnMemoryChipData(
                      title: r.title ?? '记忆#${r.memoryId}',
                      snippet: r.snippet ?? '',
                    ),
                  )
                  .toList(),
              onTap: (i) => _openRecalled(_lastRecalls![i]),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        DawnPromptComposer(
          controller: _chatController,
          busy: _sending,
          enabled: !_sending,
          modelLabel: '拾光 · AI',
          hint: 'Enter 发送 · Shift+Enter 换行',
          placeholder: '说点什么，或者只发一张照片…',
          showAttach: true,
          autofocus: widget.freshPhoto,
          onAttach: _sending ? null : _sendImage,
          onSend: (text) {
            final content = text.trim();
            if (content.isEmpty || _sending) return;
            _chatController.clear();
            _sendText(content);
          },
        ),
      ],
    );
  }
}

/// 凝聚成功后的沉淀扩散动画：三圈按等级逐层亮起。
class _SedimentRipple extends StatelessWidget {
  const _SedimentRipple({required this.level});

  final int level;

  @override
  Widget build(BuildContext context) {
    final color = switch (level) {
      3 => AppColors.primaryStrong,
      2 => AppColors.primary,
      _ => AppColors.textMuted,
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => SizedBox(
        height: 56,
        child: Center(
          child: CustomPaint(
            size: const Size(160, 56),
            painter: _RipplePainter(progress: value, level: level, color: color),
          ),
        ),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter({
    required this.progress,
    required this.level,
    required this.color,
  });

  final double progress;
  final int level;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2;
    final rings = level.clamp(1, 3);
    for (var i = 0; i < rings; i += 1) {
      final local = ((progress - i * 0.18).clamp(0.0, 1.0));
      if (local <= 0) continue;
      final radius = 6 + local * (28 + i * 10);
      paint.color = color.withValues(alpha: (1 - local) * 0.55);
      canvas.drawCircle(center, radius, paint);
    }
    final dot = Paint()..color = color.withValues(alpha: 0.85);
    canvas.drawCircle(center, 3, dot);
  }

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.level != level;
}






