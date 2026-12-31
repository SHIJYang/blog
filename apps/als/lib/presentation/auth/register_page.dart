import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../state/auth_state.dart';
import '../widgets/uiverse/uiverse_widgets.dart';

/// 注册页 —— 与登录页同一编辑部范式。
/// username 4-20 位、password 6-20 位、nickname、email（后端校验为准）。
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _nickname = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _username.dispose();
    _nickname.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    try {
      await context.read<AuthState>().register(
            username: _username.text.trim(),
            password: _password.text,
            nickname: _nickname.text.trim(),
            email: _email.text.trim(),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('注册成功，请登录')),
        );
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('注册')),
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppLayout.form),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                          child: Divider(
                            color: AppColors.borderSubtle,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      '创建账号',
                      style: AppFonts.serif(
                        34,
                        weight: FontWeight.w500,
                        color: AppColors.textPrimary,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      '留下一个名字，开始拾光与念生。',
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
                      textInputAction: TextInputAction.next,
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        if (s.length < 4 || s.length > 20) return '用户名需 4-20 位';
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    UiverseFloatingField(
                      controller: _nickname,
                      label: '昵称',
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v == null || v.trim().isEmpty) ? '请输入昵称' : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    UiverseFloatingField(
                      controller: _email,
                      label: '邮箱',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: (v) {
                        final s = v?.trim() ?? '';
                        if (s.isEmpty) return '请输入邮箱';
                        if (!s.contains('@') || !s.contains('.')) return '邮箱格式不正确';
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    UiverseFloatingField(
                      controller: _password,
                      label: '密码',
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      validator: (v) {
                        final s = v ?? '';
                        // 与后端 services/user.ts 的策略保持一致
                        if (s.length < 8 || s.length > 20) return '密码需 8-20 位';
                        if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) {
                          return '密码需同时包含字母和数字';
                        }
                        return null;
                      },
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
                          : const Text('注册'),
                    ),
                    const SizedBox(height: AppSpacing.lg),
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
