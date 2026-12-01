import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/config/app_config.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/feedback.dart';
import '../../state/auth_state.dart';
import '../../state/pin_state.dart';
import '../shiguang/emotions_page.dart';
import '../shiguang/public_square_page.dart';

/// 我的：账号信息 / 封存 PIN / 入口 / 退出。
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  @override
  void initState() {
    super.initState();
    // 每次进来都同步一次 PIN 状态（令牌 5 分钟滑动，可能已过期）。
    // 放在首帧之后：refresh 会 notifyListeners，build 期间通知会炸。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PinState>().refresh().then((_) {}, onError: (_) {});
      }
    });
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
                        radius: 24,
                        backgroundColor: AppColors.navActiveBg,
                        child: Text(
                          (auth.username.isNotEmpty ? auth.username[0] : '?')
                              .toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.primaryStrong,
                            fontSize: 20,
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
                              auth.username.isEmpty ? '（未登录）' : auth.username,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '角色：${_roleLabel(auth.role)}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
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
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(
                    color: AppColors.error.withValues(alpha: 0.4),
                  ),
                ),
                onPressed: () => context.read<AuthState>().logout(),
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('退出登录'),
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
