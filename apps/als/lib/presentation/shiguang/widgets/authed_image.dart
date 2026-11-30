import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_theme.dart';

/// 受控照片加载。
///
/// - 相对路径（storage=1 受控存储）→ 拼 `?token=<JWT>`，封存记忆再拼 sealedToken；
/// - 绝对 http(s)（storage=2 历史 picui）原样加载，不强加 token（红线：不回滚历史）。
class AuthedImage extends StatelessWidget {
  const AuthedImage({
    super.key,
    required this.url,
    this.token,
    this.sealedToken,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final String url;
  final String? token;
  final String? sealedToken;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final resolved = ApiClient.resolveImageUrl(
      url,
      token: token,
      sealedToken: sealedToken,
    );
    return Image.network(
      resolved,
      width: width,
      height: height,
      fit: fit,
      // 跨源加载失败 / 404 / 403 时占位，不让整卡崩掉
      errorBuilder: (_, _, _) => _placeholder(),
      frameBuilder: (context, child, frame, wasSync) {
        if (wasSync) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 150),
          child: child,
        );
      },
    );
  }

  Widget _placeholder() {
    return Container(
      width: width,
      height: height,
      color: AppColors.surface,
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, size: 18, color: AppColors.textMuted),
    );
  }
}
