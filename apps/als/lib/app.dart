import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'presentation/auth/login_page.dart';
import 'presentation/shell/app_shell.dart';
import 'state/auth_state.dart';

/// 应用入口 Widget：按登录态分流（unknown → 启动屏）。
class AlsApp extends StatelessWidget {
  const AlsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      scrollBehavior: const AppScrollBehavior(),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: switch (auth.status) {
        AuthStatus.unknown => const _Splash(key: ValueKey('splash')),
        AuthStatus.unauthenticated => const LoginPage(key: ValueKey('login')),
        AuthStatus.authenticated => const AppShell(key: ValueKey('shell')),
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.auto_awesome, size: 36, color: AppColors.primary),
            const SizedBox(height: AppSpacing.md),
            Text('念生', style: AppFonts.serif(28, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
