import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/memory_models.dart';
import 'authed_image.dart';

/// 「拾光正在输入…」指示气泡（网络在途时显示）。
class TypingBubble extends StatelessWidget {
  const TypingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          color: AppColors.elevated,
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text('拾光正在输入…', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// 对话气泡：用户靠右（金底），AI 靠左（白底）；图片消息内嵌受控图片。
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    required this.jwt,
    required this.sealedToken,
    this.extraImgUrl,
  });

  final MemoryMessage message;
  final String? jwt;
  final String? sealedToken;

  /// 乐观图片消息：上传响应里的 imgUrl（历史刷新后走 message.imgUrl）。
  final String? extraImgUrl;

  @override
  Widget build(BuildContext context) {
    final alignRight = message.isUser || message.isImage;
    final imgUrl = extraImgUrl ?? message.imgUrl;
    return Align(
      alignment: alignRight ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        constraints: const BoxConstraints(maxWidth: 480),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.card),
          color: alignRight ? AppColors.primarySoft : AppColors.elevated,
          border: Border.all(
            color: alignRight ? AppColors.primaryMedium : AppColors.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.isImage && imgUrl?.isNotEmpty == true)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.button),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 320,
                    maxHeight: 240,
                  ),
                  child: AuthedImage(
                    url: imgUrl!,
                    token: jwt,
                    sealedToken: sealedToken,
                    fit: BoxFit.contain,
                  ),
                ),
              )
            else if (message.content?.isNotEmpty == true)
              SelectableText(
                message.content!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
          ],
        ),
      ),
    );
  }
}

/// 小标签（类型 / 状态 / 情绪 / 召回提示共用）。
class MiniBadge extends StatelessWidget {
  const MiniBadge({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.code),
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, color: color, height: 1.4),
      ),
    );
  }
}
