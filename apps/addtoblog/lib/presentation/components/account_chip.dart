import 'package:flutter/material.dart';

import '../../core/theme/app_tokens.dart';

/// 账号区：用户名 + 退出登录。纯文字，不带头像与图标。
class AccountChip extends StatelessWidget {
  const AccountChip({super.key, this.username, this.role, this.onLogout});

  final String? username;
  final String? role;
  final VoidCallback? onLogout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final name = username?.trim();
    // 已登录但拿不到用户名时退化成「已登录」，
    // 不能因为缺名字就把「退出登录」藏起来（否则用户只能等 token 过期）。
    final label = (name != null && name.isNotEmpty) ? name : '已登录';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.bodyMedium?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (onLogout != null) ...[
          const SizedBox(width: AppSpacing.xs),
          TextButton(
            onPressed: onLogout,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            ),
            child: const Text('退出登录'),
          ),
        ],
      ],
    );
  }
}
