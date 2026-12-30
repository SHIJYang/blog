import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/models/memory_models.dart';
import '../../widgets/uiverse/uiverse_widgets.dart';
import 'authed_image.dart';

/// 「拾光正在输入…」指示（网络在途时显示，无边框轻量行）。
class TypingBubble extends StatelessWidget {
  const TypingBubble({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const UiverseBouncingDots(size: 6),
          const SizedBox(width: AppSpacing.sm),
          Text('拾光正在输入…', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// 对话消息：用户靠右（浅金底，无描边），AI 靠左（纸面正文，不套气泡边框）；
/// 图片消息内嵌受控图片。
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

    if (message.isImage && imgUrl?.isNotEmpty == true) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: AppSpacing.sm),
          constraints: const BoxConstraints(maxWidth: 320, maxHeight: 240),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.button),
            child: AuthedImage(
              url: imgUrl!,
              token: jwt,
              sealedToken: sealedToken,
              fit: BoxFit.contain,
            ),
          ),
        ),
      );
    }

    if (!alignRight) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.smPlus),
        child: SelectableText(
          message.content ?? '',
          style: AppFonts.serif(
            16,
            color: AppColors.textPrimary,
            height: 1.7,
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.smPlus,
          vertical: AppSpacing.sm,
        ),
        constraints: const BoxConstraints(maxWidth: 480),
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: SelectableText(
          message.content ?? '',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}
