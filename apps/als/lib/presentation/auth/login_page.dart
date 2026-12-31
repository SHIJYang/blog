import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../state/auth_state.dart';
import '../widgets/uiverse/uiverse_widgets.dart';
import 'register_page.dart';

/// 登录页 —— 纸页编辑感：品牌抬头 + 常驻标签输入 + 浅金主按钮 + 下划线文字入口。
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppLayout.form),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 品牌抬头：一行等宽小字 + 细线，下面是衬线大标题
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(
                          AppConfig.appName,
                          style: AppFonts.mono(
                            size: 12,
                            color: AppColors.textMuted,
                            letterSpacing: 3,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.smPlus),
                        const Expanded(
                          child: Divider(color: AppColors.borderSubtle, height: 1),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      '登录',
                      style: AppFonts.serif(34, weight: FontWeight.w500, color: AppColors.textPrimary, height: 1.2),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      '回到你的拾光与念生。',
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.6,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    UiverseFloatingField(
                      controller: _username,
                      label: '用户名',
                      validator: (v) => (v == null || v.trim().isEmpty) ? '请输入用户名' : null,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: AppSpacing.md),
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
                    const SizedBox(height: AppSpacing.sm),
                    Center(
                      child: UiverseCtaButton(
                        label: '注册账号',
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const RegisterPage()),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
