import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/public_models.dart';
import '../../data/services/public_service.dart';
import '../../state/auth_state.dart';
import 'public_memory_detail_page.dart';
import 'widgets/authed_image.dart';
import '../widgets/paged_list_view.dart';

/// 公开记忆列表（只读）。[PublicSquarePage] 把它作为「记忆」Tab 内容复用。
class PublicMemoriesPage extends StatelessWidget {
  const PublicMemoriesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.breakpoint;
    return Scaffold(
      appBar: AppBar(title: const Text('公开记忆')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? AppLayout.wide : double.infinity),
          child: const PublicMemoriesList(),
        ),
      ),
    );
  }
}

/// 公开广场「记忆」Tab 的列表主体（无 Scaffold）。
class PublicMemoriesList extends StatelessWidget {
  const PublicMemoriesList({super.key});

  @override
  Widget build(BuildContext context) {
    final token = context.read<AuthState>().token;
    final service = PublicMemoryService(context.read<ApiClient>());
    return PagedListView<PublicMemory>(
      fetch: (current, size, {bool refresh = false}) =>
          service.page(current: current, size: size, refresh: refresh),
      emptyMessage: '还没有人把记忆公开在这里。',
      emptyHint: '在记忆详情里把隐私设为「公开」，它就会出现在这里，也能被投影为文章。',
      emptyIcon: Icons.public_outlined,
      itemPadding: EdgeInsets.zero,
      itemBuilder: (context, item, _) => _PublicMemoryRow(
        item: item,
        token: token,
        onTap: () => _openDetail(context, item),
      ),
    );
  }

  void _openDetail(BuildContext context, PublicMemory item) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PublicMemoryDetailPage(memoryId: item.id),
      ),
    );
  }
}

class _PublicMemoryRow extends StatelessWidget {
  const _PublicMemoryRow({required this.item, required this.token, this.onTap});

  final PublicMemory item;
  final String? token;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final metaStyle = Theme.of(context).textTheme.labelSmall;
    final hasCover = item.coverPhoto?.isNotEmpty == true;
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
      ),
      child: Semantics(
        button: onTap != null,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.button),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.smPlus),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title?.isNotEmpty == true ? item.title! : '（无标题）',
                          style: AppFonts.serif(
                            19,
                            weight: FontWeight.w600,
                            color: AppColors.textPrimary,
                            height: 1.35,
                          ),
                        ),
                        if (item.diary?.isNotEmpty == true) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            item.diary!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final e in item.emotionList.take(2))
                              Text(
                                e,
                                style: metaStyle?.copyWith(color: emotionColor(e)),
                              ),
                            Text(
                              (item.authorNickname?.isNotEmpty == true)
                                  ? item.authorNickname!
                                  : '匿名',
                              style: metaStyle,
                            ),
                            Text(
                              formatDate(item.finishTime ?? item.createTime),
                              style: metaStyle,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (hasCover) ...[
                    const SizedBox(width: AppSpacing.md),
                    SizedBox(
                      width: 88,
                      height: 88,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.tag),
                        child: AuthedImage(
                          url: item.coverPhoto!,
                          token: token,
                          fit: BoxFit.cover,
                          cacheWidth: 176,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
