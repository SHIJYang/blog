import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';
import '../providers/blog_upload_provider.dart';

/// 账号面板：改昵称/邮箱、改密码、退出登录。
///
/// 发布器是工具型窗口，不做头像上传（图片要额外走图床，收益不大）；
/// 昵称决定标题栏显示，邮箱用于后端唯一性校验，密码则是安全底线。
class AccountDialog extends StatefulWidget {
  const AccountDialog({super.key, required this.provider});

  final BlogUploadProvider provider;

  @override
  State<AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<AccountDialog> {
  late final TextEditingController _nickname;
  late final TextEditingController _email;
  final _oldPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  bool _savingProfile = false;
  bool _savingPassword = false;
  String? _profileError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _nickname = TextEditingController(text: widget.provider.displayName ?? '');
    _email = TextEditingController(text: widget.provider.email ?? '');
  }

  @override
  void dispose() {
    _nickname.dispose();
    _email.dispose();
    _oldPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final nickname = _nickname.text.trim();
    final email = _email.text.trim();
    if (nickname.isEmpty) {
      setState(() => _profileError = '昵称不能为空');
      return;
    }
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() => _profileError = '邮箱格式不正确');
      return;
    }

    setState(() {
      _savingProfile = true;
      _profileError = null;
    });
    final error = await widget.provider.updateProfile(
      nickname: nickname,
      email: email,
    );
    if (!mounted) return;
    setState(() {
      _savingProfile = false;
      _profileError = error;
    });
  }

  Future<void> _savePassword() async {
    final oldPassword = _oldPassword.text;
    final newPassword = _newPassword.text;
    final confirm = _confirmPassword.text;

    String? error;
    if (oldPassword.isEmpty) {
      error = '请输入原密码';
    } else if (newPassword.length < 8 || newPassword.length > 20) {
      error = '新密码需 8-20 位';
    } else if (!RegExp(r'[A-Za-z]').hasMatch(newPassword) ||
        !RegExp(r'\d').hasMatch(newPassword)) {
      error = '新密码需同时包含字母和数字';
    } else if (confirm != newPassword) {
      error = '两次输入不一致';
    }

    if (error != null) {
      setState(() => _passwordError = error);
      return;
    }

    setState(() {
      _savingPassword = true;
      _passwordError = null;
    });
    final message = await widget.provider.changePassword(
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
    if (!mounted) return;
    setState(() {
      _savingPassword = false;
      _passwordError = message;
      if (message == null) {
        _oldPassword.clear();
        _newPassword.clear();
        _confirmPassword.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final provider = widget.provider;

    return AlertDialog(
      title: const Text('账号'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: scheme.primaryContainer,
                    child: Text(
                      provider.displayName?.trim().isNotEmpty == true
                          ? provider.displayName!.trim()[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          provider.displayName ?? '未登录',
                          style: theme.textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '@${provider.username ?? '—'} · ${_roleLabel(provider.role)}',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('基本资料', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _nickname,
                decoration: const InputDecoration(
                  labelText: '昵称',
                  hintText: '显示在标题栏',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _email,
                decoration: const InputDecoration(labelText: '邮箱'),
              ),
              if (_profileError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _profileError!,
                  style: TextStyle(fontSize: 12, color: scheme.error),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: _savingProfile ? null : _saveProfile,
                  child: Text(_savingProfile ? '保存中…' : '保存资料'),
                ),
              ),
              const Divider(height: AppSpacing.xl),
              Text('修改密码', style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _oldPassword,
                obscureText: true,
                decoration: const InputDecoration(labelText: '原密码'),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _newPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: '新密码',
                  hintText: '8-20 位，含字母和数字',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _confirmPassword,
                obscureText: true,
                decoration: const InputDecoration(labelText: '确认新密码'),
              ),
              if (_passwordError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _passwordError!,
                  style: TextStyle(fontSize: 12, color: scheme.error),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.tonal(
                  onPressed: _savingPassword ? null : _savePassword,
                  child: Text(_savingPassword ? '提交中…' : '更新密码'),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }

  String _roleLabel(String? role) => switch (role) {
        'ADMIN' => '管理员',
        'AUTHOR' => '作者',
        _ => '读者',
      };
}
