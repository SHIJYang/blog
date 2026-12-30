import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../state/auth_state.dart';
import '../widgets/uiverse/uiverse_widgets.dart';
import 'register_page.dart';

/// 登录页 —— frontend 编辑部范式：衬线大标题 + 细分隔线 + 下划线输入 + 浅金主按钮。
/// 失败只提示（业务 401 = 用户名或密码错误），不跳转。
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    try {
      await context.read<AuthState>().login(_username.text.trim(), _password.text);
      // AuthState 变更后 AuthGate 自动切换，无需手动导航
    } on ApiException catch (e) {
      if (mounted) _showError(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '登录',
                    textAlign: TextAlign.center,
                    style: AppFonts.serif(52, color: AppColors.textPrimary, letterSpacing: -1),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    AppConfig.appName,
                    textAlign: TextAlign.center,
                    style: AppFonts.mono(size: 12, color: AppColors.textMuted, letterSpacing: 4),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Center(
                    child: Container(width: 40, height: 1, color: AppColors.primary),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  UiverseFloatingField(
                    controller: _username,
                    label: '用户名',
                    validator: (v) => (v == null || v.trim().isEmpty) ? '请输入用户名' : null,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  UiverseFloatingField(
                    controller: _password,
                    label: '密码',
                    obscureText: true,
                    validator: (v) => (v == null || v.isEmpty) ? '请输入密码' : null,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ElevatedButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimaryButton,
                            ),
                          )
                        : const Text('登录'),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const RegisterPage()),
                      ),
                      child: const Text('注册账号'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
