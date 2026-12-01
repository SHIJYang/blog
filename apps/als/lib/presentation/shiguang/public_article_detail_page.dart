import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/article_markdown.dart';
import '../../core/utils/labels.dart';
import '../../data/models/public_models.dart';
import '../../data/services/public_service.dart';
import '../../state/auth_state.dart';
import '../widgets/states.dart';
import 'memory_detail_page.dart';
import 'widgets/authed_image.dart';
import 'widgets/html_content.dart';

/// 公开文章阅读页：免登录只读，正文 HTML 由 [HtmlContent] 渲染。
class PublicArticleDetailPage extends StatefulWidget {
  const PublicArticleDetailPage({super.key, required this.articleId});

  final int articleId;

  @override
  State<PublicArticleDetailPage> createState() =>
      _PublicArticleDetailPageState();
}

class _PublicArticleDetailPageState extends State<PublicArticleDetailPage> {
  late final PublicArticleService _service;
  PublicArticle? _article;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = PublicArticleService(context.read<ApiClient>());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final article = await _service.detail(widget.articleId);
      if (!mounted) return;
      setState(() {
        _article = article;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final token = context.watch<AuthState>().token;
    final wide = MediaQuery.of(context).size.width >= 900;
    return Scaffold(
      appBar: AppBar(title: const Text('文章')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 760 : double.infinity),
          child: _buildBody(token),
        ),
      ),
    );
  }

  Widget _buildBody(String? token) {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) return LoadStateView(error: _error, onRetry: _load);
    final article = _article;
    if (article == null) {
      return const EmptyState(
        message: '这篇文章不存在，或已下架。',
        icon: Icons.article_outlined,
      );
    }

    final content = article.content?.trim() ?? '';
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        if (article.coverImage?.isNotEmpty == true) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: AuthedImage(
              url: article.coverImage!,
              token: token,
              width: double.infinity,
              height: 240,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Text(
          article.title?.isNotEmpty == true ? article.title! : '（无标题）',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (article.authorName?.isNotEmpty == true) ...[
              const Icon(
                Icons.person_outline,
                size: 13,
                color: AppColors.textMuted,
              ),
              Text(
                article.authorName!,
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
            Text(
              formatDateTime(article.createTime),
              style: Theme.of(context).textTheme.labelSmall,
            ),
            Text(
              '${article.views} 次阅读',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        if (article.categories.isNotEmpty || article.tags.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final c in article.categories)
                _Pill(text: c, color: AppColors.primaryStrong),
              for (final t in article.tags)
                _Pill(text: '#$t', color: AppColors.info),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        const Divider(),
        const SizedBox(height: AppSpacing.md),
        if (content.isEmpty)
          Text(
            article.summary?.isNotEmpty == true
                ? article.summary!
                : '这篇文章还没有正文。',
            style: Theme.of(context).textTheme.bodyLarge,
          )
        else
          HtmlContent(html: articleContentToHtml(content), token: token),
        const SizedBox(height: AppSpacing.xxl),
        Center(
          child: Text(
            article.sourceMemoryId != null ? '来自拾光记忆 · 公开文章' : '公开文章',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        // 反链：文章 → 原记忆（仅登录用户，读者进自己的拾光继续对话）
        if (article.sourceMemoryId != null && token != null) ...[
          const SizedBox(height: AppSpacing.md),
          Center(
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      MemoryDetailPage(memoryId: article.sourceMemoryId!),
                ),
              ),
              icon: const Icon(Icons.chat_bubble_outline, size: 16),
              label: const Text('回到原记忆'),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.color});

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
        color: color.withValues(alpha: 0.10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(text, style: TextStyle(fontSize: 11, color: color)),
    );
  }
}
