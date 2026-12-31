import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../niansheng/niansheng_board_page.dart';
import '../profile/profile_page.dart';
import '../shiguang/shiguang_home_page.dart';

/// 应用壳：桌面/Web 宽屏用 NavigationRail，窄屏（移动）用 NavigationBar。
///
/// 三个 Tab：拾光（时光轴）/ 念生（六态看板）/ 我的（账号与 PIN）。
/// 拾光与念生的表现层互不引用（红线），共享只经 core / data。
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const _pages = <Widget>[
    ShiguangHomePage(),
    NianshengBoardPage(),
    ProfilePage(),
  ];

  static const _destinations = <String, IconData>{
    '拾光': Icons.auto_awesome_outlined,
    '念生': Icons.emoji_objects_outlined,
    '我的': Icons.person_outline,
  };

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations.entries
        .map((e) => (label: e.key, icon: e.value))
        .toList(growable: false);

    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= AppLayout.breakpoint;
      if (wide) {
        return Scaffold(
          body: Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: (i) => setState(() => _index = i),
                labelType: NavigationRailLabelType.all,
                leading: const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.lg),
                  child: _BrandMark(),
                ),
                destinations: [
                  for (final d in destinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.icon),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: IndexedStack(index: _index, children: _pages)),
            ],
          ),
        );
      }
      return Scaffold(
        body: IndexedStack(index: _index, children: _pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            for (final d in destinations)
              NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.icon),
                label: d.label,
              ),
          ],
        ),
      );
    });
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Icon(Icons.auto_awesome, color: AppColors.primary, size: 26),
        const SizedBox(height: AppSpacing.sm),
        Text('念生', style: AppFonts.serif(19, weight: FontWeight.w600, color: AppColors.textPrimary)),
      ],
    );
  }
}
