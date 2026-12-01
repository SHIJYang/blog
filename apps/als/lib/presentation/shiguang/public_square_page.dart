import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import 'public_articles_page.dart';
import 'public_memories_page.dart';

/// 公开广场：一个入口两个读面 —— 公开记忆 / 公开文章。
///
/// 两者都免登录可读，作者只出昵称；列表与详情都不依赖登录态。
class PublicSquarePage extends StatelessWidget {
  const PublicSquarePage({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 900;
    return DefaultTabController(
      length: 2,
      initialIndex: initialIndex,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('公开广场'),
          bottom: const TabBar(
            labelColor: AppColors.primaryStrong,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            dividerColor: AppColors.border,
            tabs: [
              Tab(text: '记忆'),
              Tab(text: '文章'),
            ],
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 880 : double.infinity),
            child: const TabBarView(
              children: [PublicMemoriesList(), PublicArticlesList()],
            ),
          ),
        ),
      ),
    );
  }
}
