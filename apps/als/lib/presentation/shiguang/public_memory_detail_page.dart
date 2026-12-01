import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/public_models.dart';
import '../../data/services/public_service.dart';
import '../../state/auth_state.dart';
import '../widgets/states.dart';
import 'widgets/authed_image.dart';

/// 公开记忆详情：免登录只读，作者只显示昵称/头像。
class PublicMemoryDetailPage extends StatefulWidget {
  const PublicMemoryDetailPage({super.key, required this.memoryId});

  final int memoryId;

  @override
  State<PublicMemoryDetailPage> createState() => _PublicMemoryDetailPageState();
}

class _PublicMemoryDetailPageState extends State<PublicMemoryDetailPage> {
  late final PublicMemoryService _service;
  PublicMemory? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = PublicMemoryService(context.read<ApiClient>());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await _service.detail(widget.memoryId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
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
      appBar: AppBar(title: const Text('公开记忆')),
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
    final item = _detail;
    if (item == null) {
      return const EmptyState(
        message: '这条记忆不存在，或已不再公开。',
        icon: Icons.public_off_outlined,
      );
    }

    final diary = item.diary?.trim() ?? '';
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        if (item.coverPhoto?.isNotEmpty == true) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: AuthedImage(
              url: item.coverPhoto!,
              token: token,
              width: double.infinity,
              height: 240,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        Text(
          item.title?.isNotEmpty == true ? item.title! : '（无标题）',
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(
              Icons.person_outline,
              size: 13,
              color: AppColors.textMuted,
            ),
            Text(
              item.authorNickname?.isNotEmpty == true
                  ? item.authorNickname!
                  : '匿名',
              style: Theme.of(context).textTheme.labelSmall,
            ),
            Text(
              formatDateTime(item.finishTime ?? item.createTime),
              style: Theme.of(context).textTheme.labelSmall,
            ),
            for (final e in item.emotionList)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.code),
                  color: emotionColor(e).withValues(alpha: 0.12),
                ),
                child: Text(
                  e,
                  style: TextStyle(fontSize: 11, color: emotionColor(e)),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const Divider(),
        const SizedBox(height: AppSpacing.md),
        if (diary.isEmpty)
          Text('这条记忆还没有公开正文。', style: Theme.of(context).textTheme.bodySmall)
        else
          SelectableText(diary, style: Theme.of(context).textTheme.bodyLarge),
        const SizedBox(height: AppSpacing.xxl),
        Center(
          child: Text(
            '来自拾光 · 公开记忆',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}
