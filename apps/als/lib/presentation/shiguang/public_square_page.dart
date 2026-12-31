import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../widgets/app_ui.dart';
import 'public_articles_page.dart';
import 'public_memories_page.dart';

/// 公开广场：一个入口两个读面 —— 公开记忆 / 公开文章。
///
/// 两者都免登录可读，作者只出昵称；列表与详情都不依赖登录态。
class PublicSquarePage extends StatefulWidget {
  const PublicSquarePage({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<PublicSquarePage> createState() => _PublicSquarePageState();
}

class _PublicSquarePageState extends State<PublicSquarePage> {
  late int _index = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= AppLayout.breakpoint;
    return Scaffold(
      appBar: AppBar(
        title: const Text('公开广场'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: Row(
                children: [
                  AppTabOption(
                    label: '记忆',
                    selected: _index == 0,
                    onTap: () => setState(() => _index = 0),
                  ),
                  AppTabOption(
                    label: '文章',
                    selected: _index == 1,
                    onTap: () => setState(() => _index = 1),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: wide ? AppLayout.wide : double.infinity,
          ),
          child: _index == 0
              ? const PublicMemoriesList()
              : const PublicArticlesList(),
        ),
      ),
    );
  }
}
