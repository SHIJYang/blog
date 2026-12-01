import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/labels.dart';

/// 隐私切换菜单：私密 / 公开（会立即投影到博客）/ 封存（需 PIN）。
class PrivacyMenu extends StatelessWidget {
  const PrivacyMenu({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final int current;
  final void Function(int) onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      initialValue: current,
      tooltip: '隐私',
      onSelected: onChanged,
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(privacyIcon(current), size: 16, color: privacyColor(current)),
          const SizedBox(width: 4),
          Text(
            privacyLabel(current),
            style: TextStyle(fontSize: 13, color: privacyColor(current)),
          ),
          const Icon(Icons.expand_more, size: 16, color: AppColors.textMuted),
        ],
      ),
      itemBuilder: (context) => const [
        PopupMenuItem(value: 1, child: Text('私密 · 只有自己')),
        PopupMenuItem(value: 0, child: Text('公开 · 会立即发布到博客')),
        PopupMenuItem(value: 2, child: Text('封存 · 需要 PIN 解锁')),
      ],
    );
  }
}
