import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/feedback.dart';
import '../../../state/pin_state.dart';

/// 封存门：打开封存记忆（详情/对话/照片）前调用。
///
/// 返回 true 表示已解锁；false 表示用户放弃、被锁定或还没设 PIN。
/// 流程：查 /pin/status → 未设 PIN 引导去设置 → 已锁展示提示 → 弹 PIN 输入。
Future<bool> ensureSealUnlocked(BuildContext context) async {
  final pin = context.read<PinState>();
  try {
    await pin.refresh();
  } on ApiException catch (e) {
    if (context.mounted) showAppMessage(context, e.message);
    return false;
  }
  final status = pin.status;
  if (status == null || !status.hasPin) {
    if (context.mounted) showAppMessage(context, '还没有设置封存 PIN，先在「我的」里设置一个吧');
    return false;
  }
  if (status.unlocked) return true;
  if (!context.mounted) return false;
  if (status.locked) {
    final until = status.lockedUntil;
    showAppMessage(
      context,
      'PIN 已锁定${until == null ? '' : '，至 ${until.hour.toString().padLeft(2, '0')}:${until.minute.toString().padLeft(2, '0')}'}',
    );
    return false;
  }
  final unlocked = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const _PinDialog(),
  );
  return unlocked ?? false;
}

class _PinDialog extends StatefulWidget {
  const _PinDialog();

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _controller = TextEditingController();
  bool _verifying = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final value = _controller.text.trim();
    if (value.length < 4 || value.length > 6 || int.tryParse(value) == null) {
      setState(() => _error = 'PIN 为 4-6 位数字');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      await context.read<PinState>().verify(value);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() {
        _verifying = false;
        // 403 = PIN 错误；423 = 连续 5 次错误已锁定
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('解锁封存'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '封存的记忆需要 PIN 解锁，令牌 5 分钟内有效。',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _controller,
            autofocus: true,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            enabled: !_verifying,
            style: const TextStyle(letterSpacing: 6),
            decoration: InputDecoration(
              hintText: '4-6 位数字',
              counterText: '',
              errorText: _error,
            ),
            onSubmitted: (_) => _verify(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _verifying ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: _verifying ? null : _verify,
          child: _verifying
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('解锁'),
        ),
      ],
    );
  }
}
