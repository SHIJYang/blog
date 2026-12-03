import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/feedback.dart';
import '../../core/utils/image_pick.dart';
import '../../state/auth_state.dart';

/// 编辑个人资料：昵称 / 邮箱 / 头像。
///
/// 只改这三项是刻意的：用户名是登录凭据、角色与状态属于管理员权限，
/// 后端 `/api/auth/profile` 也不接收它们（防止拿到 token 后自我提权）。
class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late final TextEditingController _nickname;
  late final TextEditingController _email;
  String _avatar = '';
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final profile = context.read<AuthState>().profile;
    _nickname = TextEditingController(text: profile?.nickname ?? '');
    _email = TextEditingController(text: profile?.email ?? '');
    _avatar = profile?.avatar ?? '';
  }

  @override
  void dispose() {
    _nickname.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    if (_uploading) return;
    // 先取出 AuthState，避免 await 之后再用 context（异步间隙里页面可能已销毁）
    final auth = context.read<AuthState>();
    try {
      final picked = await pickUploadImage(context, allowCamera: true);
      if (picked == null || !mounted) return;
      setState(() => _uploading = true);
      final bytes = await picked.file.readAsBytes();
      final url = await auth.uploadAvatar(
        bytes,
        picked.file.name.isEmpty ? 'avatar.jpg' : picked.file.name,
      );
      if (!mounted) return;
      setState(() => _avatar = url);
      showAppMessage(context, '头像已更新');
    } catch (e) {
      if (mounted) showAppError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removeAvatar() async {
    final auth = context.read<AuthState>();
    setState(() => _uploading = true);
    try {
      await auth.updateProfile(avatar: '');
      if (!mounted) return;
      setState(() => _avatar = '');
      showAppMessage(context, '头像已移除');
    } catch (e) {
      if (mounted) showAppError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    final nickname = _nickname.text.trim();
    final email = _email.text.trim();
    if (nickname.isEmpty) {
      showAppMessage(context, '昵称不能为空');
      return;
    }
    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      showAppMessage(context, '邮箱格式不正确');
      return;
    }

    setState(() => _saving = true);
    try {
      await context.read<AuthState>().updateProfile(
            nickname: nickname,
            email: email,
          );
      if (!mounted) return;
      showAppMessage(context, '资料已保存');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showAppError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final wide = MediaQuery.of(context).size.width >= 900;
    final initial = _nickname.text.trim().isEmpty
        ? (auth.profile?.initial ?? '?')
        : _nickname.text.trim()[0].toUpperCase();

    return Scaffold(
      appBar: AppBar(title: const Text('编辑资料')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 560 : double.infinity),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: AppColors.navActiveBg,
                        backgroundImage:
                            _avatar.isEmpty ? null : NetworkImage(_avatar),
                        child: _avatar.isEmpty
                            ? Text(
                                initial,
                                style: const TextStyle(
                                  color: AppColors.primaryStrong,
                                  fontSize: 30,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _uploading ? null : _pickAvatar,
                            icon: _uploading
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.photo_camera_outlined, size: 18),
                            label: Text(_uploading ? '上传中…' : '更换头像'),
                          ),
                          if (_avatar.isNotEmpty) ...[
                            const SizedBox(width: AppSpacing.sm),
                            TextButton(
                              onPressed: _uploading ? null : _removeAvatar,
                              child: const Text(
                                '移除',
                                style: TextStyle(color: AppColors.error),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        '@${auth.profile?.username ?? auth.username}',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '用户名是登录凭据，如需修改请联系管理员',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _nickname,
                        maxLength: 50,
                        decoration: const InputDecoration(
                          labelText: '昵称',
                          hintText: '展示在文章与评论中',
                          counterText: '',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: '邮箱',
                          hintText: 'name@example.com',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: Text(_saving ? '保存中…' : '保存'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
