import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/feedback.dart';
import '../../data/models/persona_models.dart';
import '../../data/services/ai_persona_service.dart';
import '../../state/auth_state.dart';
import '../../state/pin_state.dart';
import '../shiguang/emotions_page.dart';
import '../shiguang/public_square_page.dart';
import '../shiguang/widgets/persona_picker_sheet.dart';
import '../widgets/uiverse/uiverse_widgets.dart';
import 'annual_report_page.dart';
import 'profile_edit_page.dart';

/// 我的：账号信息 / 封存 PIN / 入口 / 退出。
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  AiPersonaState? _personaState;
  bool _personaLoading = false;

  @override
  void initState() {
    super.initState();
    // 每次进来都同步一次 PIN 状态（令牌 5 分钟滑动，可能已过期）。
    // 放在首帧之后：refresh 会 notifyListeners，build 期间通知会炸。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PinState>().refresh().then((_) {}, onError: (_) {});
        _loadPersona();
      }
    });
  }

  Future<void> _loadPersona() async {
    if (_personaLoading) return;
    setState(() => _personaLoading = true);
    try {
      final state = await AiPersonaService(context.read<ApiClient>()).list();
      if (!mounted) return;
      setState(() => _personaState = state);
    } catch (_) {
      // 人设加载失败不阻塞「我的」页面
    } finally {
      if (mounted) setState(() => _personaLoading = false);
    }
  }

  Future<void> _pickPersona() async {
    final next = await showPersonaPickerSheet(context);
    if (next == null || !mounted) return;
    setState(() => _personaState = next);
    final active = next.active;
    showAppMessage(context, '已切换为「${active?.name ?? next.activeCode}」');
  }

  String get _personaSubtitle {
    if (_personaLoading && _personaState == null) return '加载中…';
    final active = _personaState?.active;
    if (active == null) return '选择陪你聊天的 AI 性格';
    return active.tagline.isEmpty ? active.name : '${active.name} · ${active.tagline}';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final pin = context.watch<PinState>();
    final wide = MediaQuery.of(context).size.width >= 900;

    return Scaffold(
      appBar: AppBar(title: const Text('我的')),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 560 : double.infinity),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              // ---- 账号 ----
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AppColors.navActiveBg,
                        backgroundImage: auth.avatarUrl.isEmpty
                            ? null
                            : NetworkImage(auth.avatarUrl),
                        child: auth.avatarUrl.isEmpty
                            ? Text(
                                auth.profile?.initial ??
                                    (auth.username.isNotEmpty
                                        ? auth.username[0].toUpperCase()
                                        : '?'),
                                style: const TextStyle(
                                  color: AppColors.primaryStrong,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auth.displayName.isEmpty ? '（未登录）' : auth.displayName,
                              style: Theme.of(context).textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              auth.username.isEmpty ? '' : '@${auth.username}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            Text(
                              '角色：${_roleLabel(auth.profile?.role ?? auth.role)}'
                              '${(auth.profile?.email.isNotEmpty ?? false) ? ' · ${auth.profile!.email}' : ''}',
                              style: Theme.of(context).textTheme.labelSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ---- 账号管理 ----
              const SizedBox(height: AppSpacing.md),
              _SectionTitle('账号'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.badge_outlined, size: 20),
                      title: const Text('编辑资料'),
                      subtitle: const Text(
                        '昵称、邮箱与头像',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ProfileEditPage(),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.password_outlined, size: 20),
                      title: const Text('修改密码'),
                      subtitle: const Text(
                        '需验证原密码；8-20 位且含字母和数字',
                        style: TextStyle(fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => _changePasswordDialog(),
                    ),
                    ListTile(
                      leading: const Icon(Icons.schedule_outlined, size: 20),
                      title: const Text('登录信息'),
                      subtitle: Text(
                        '上次登录：${_formatTime(auth.profile?.lastLoginTime)}'
                        '\n注册于：${_formatTime(auth.profile?.createTime)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // ---- AI 性格 ----
              _SectionTitle('AI 性格'),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined, size: 20),
                  title: const Text('拾光性格'),
                  subtitle: Text(
                    _personaSubtitle,
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: _personaLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right, size: 18),
                  onTap: _pickPersona,
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // ---- 封存 PIN ----
              _SectionTitle('封存 PIN'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.lock_outline, size: 20),
                      title: Text(pin.status?.hasPin == true ? '已设置' : '未设置'),
                      subtitle: Text(
                        pin.status?.hasPin == true
                            ? (pin.status!.unlocked
                                  ? '当前已解锁（令牌 5 分钟滑动）'
                                  : '封存记忆需要 PIN 解锁')
                            : '设置后才能使用「封存」隐私级别',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      trailing: pin.status?.locked == true
                          ? const Text(
                              '已锁定',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.error,
                              ),
                            )
                          : null,
                    ),
                    ListTile(
                      leading: const Icon(Icons.key_outlined, size: 20),
                      title: Text(
                        pin.status?.hasPin == true ? '修改 PIN' : '设置 PIN',
                      ),
                      subtitle: const Text(
                        '4~6 位数字；修改后所有已解锁令牌立即失效',
                        style: TextStyle(fontSize: 12),
                      ),
                      onTap: () => _setPinDialog(),
                    ),
                    if (pin.status?.hasPin == true)
                      ListTile(
                        leading: const Icon(
                          Icons.lock_reset_outlined,
                          size: 20,
                        ),
                        title: const Text('立即上锁'),
                        subtitle: const Text(
                          '清掉本机保存的解锁令牌',
                          style: TextStyle(fontSize: 12),
                        ),
                        onTap: () async {
                          await context.read<PinState>().lock();
                          if (context.mounted) showAppMessage(context, '已上锁');
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // ---- 快捷入口 ----
              _SectionTitle('入口'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.public_outlined, size: 20),
                      title: const Text('公开广场'),
                      subtitle: const Text(
                        '公开记忆与文章（只读）',
                        style: TextStyle(fontSize: 12),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PublicSquarePage(),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.mood_outlined, size: 20),
                      title: const Text('情绪统计'),
                      subtitle: const Text(
                        '情绪锚点的分布',
                        style: TextStyle(fontSize: 12),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const EmotionsPage()),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.auto_graph_outlined, size: 20),
                      title: const Text('年度报告'),
                      subtitle: const Text(
                        '这一年的记忆、对话与公开文章',
                        style: TextStyle(fontSize: 12),
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const AnnualReportPage(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // ---- 关于 / 退出 ----
              _SectionTitle('关于'),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.info_outline, size: 20),
                  title: const Text(AppConfig.appName),
                  subtitle: Text(
                    '后端：${AppConfig.baseUrl}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              Center(
                child: UiverseLogoutButton(
                  onPressed: () => context.read<AuthState>().logout(),
                ),
              ),
              const SizedBox(height: AppSpacing.xxxl),
            ],
          ),
        ),
      ),
    );
  }

  String _roleLabel(String role) => switch (role) {
    'ADMIN' => '管理员',
    'AUTHOR' => '作者',
    _ => '读者',
  };

  Future<void> _setPinDialog() async {
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('设置封存 PIN'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              '4~6 位数字。封存记忆的列表、详情、对话都需要先输入 PIN 解锁。',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: controller,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              style: const TextStyle(letterSpacing: 6),
              decoration: const InputDecoration(
                hintText: '4-6 位数字',
                counterText: '',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    final value = controller.text.trim();
    if (confirmed != true || !mounted) return;
    if (value.length < 4 || value.length > 6 || int.tryParse(value) == null) {
      showAppMessage(context, 'PIN 为 4-6 位数字');
      return;
    }
    try {
      await context.read<PinState>().setPin(value);
      if (mounted) showAppMessage(context, 'PIN 已更新，旧解锁令牌已失效');
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    }
  }

  /// 时间展示：后端下发的是北京时间墙上时间（无时区后缀），直接本地格式化即可。
  String _formatTime(DateTime? time) {
    if (time == null) return '—';
    return DateFormat('yyyy-MM-dd HH:mm').format(time);
  }

  /// 修改密码：三个输入框 + 前端先做一遍强度校验，后端还会再校验一次。
  Future<void> _changePasswordDialog() async {
    final formKey = GlobalKey<FormState>();
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    var busy = false;

    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setLocalState) {
            Future<void> submit() async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              setLocalState(() => busy = true);
              try {
                await dialogContext.read<AuthState>().changePassword(
                      oldPassword: oldCtrl.text,
                      newPassword: newCtrl.text,
                    );
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } catch (e) {
                if (dialogContext.mounted) showAppError(dialogContext, e);
              } finally {
                if (dialogContext.mounted) setLocalState(() => busy = false);
              }
            }

            return AlertDialog(
              title: const Text('修改密码'),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '新密码 8-20 位，且需同时包含字母和数字。',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: oldCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: '原密码'),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? '请输入原密码' : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: newCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: '新密码'),
                      validator: (v) {
                        final s = v ?? '';
                        if (s.length < 8 || s.length > 20) {
                          return '密码需 8-20 位';
                        }
                        if (!RegExp(r'[A-Za-z]').hasMatch(s) ||
                            !RegExp(r'\d').hasMatch(s)) {
                          return '需同时包含字母和数字';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: confirmCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: '确认新密码'),
                      validator: (v) =>
                          v != newCtrl.text ? '两次输入不一致' : null,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: busy ? null : () => Navigator.pop(dialogContext, false),
                  child: const Text('取消'),
                ),
                ElevatedButton(
                  onPressed: busy ? null : submit,
                  child: Text(busy ? '提交中…' : '确认修改'),
                ),
              ],
            );
          },
        );
      },
    );

    oldCtrl.dispose();
    newCtrl.dispose();
    confirmCtrl.dispose();
    if (submitted == true && mounted) {
      showAppMessage(context, '密码已修改');
    }
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.xs,
        bottom: AppSpacing.sm,
      ),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}
