import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';

import '../../core/constants/file_constants.dart';
import '../../core/theme/app_tokens.dart';

/// 封面图选择区：拖入或点击上传，上传成功后显示预览。
///
/// 与 DropArea 一样直接订阅 desktop_drop 的底层事件，避免 `DropTarget`
/// 的坐标命中状态机把松手事件吞掉。
class CoverImageField extends StatefulWidget {
  const CoverImageField({
    super.key,
    required this.uploading,
    required this.enabled,
    required this.onPick,
    required this.onFilesDropped,
    required this.onClear,
    this.imageUrl,
    this.fileName,
  });

  /// 已上传成功的封面图地址（绝对地址，用于预览）。
  final String? imageUrl;

  /// 本地文件名，仅用于展示。
  final String? fileName;

  final bool uploading;
  final bool enabled;
  final VoidCallback onPick;
  final ValueChanged<List<DropItem>> onFilesDropped;
  final VoidCallback onClear;

  @override
  State<CoverImageField> createState() => _CoverImageFieldState();
}

class _CoverImageFieldState extends State<CoverImageField> {
  bool _dragging = false;

  late final RawDropListener _listener = _handleRawEvent;

  void _handleRawEvent(DropEvent event) {
    if (!mounted || !widget.enabled) return;

    if (event is DropEnterEvent || event is DropUpdateEvent) {
      if (!_dragging) setState(() => _dragging = true);
      return;
    }
    if (event is DropExitEvent) {
      if (_dragging) setState(() => _dragging = false);
      return;
    }
    if (event is DropDoneEvent) {
      if (_dragging) setState(() => _dragging = false);
      // 只接管图片；Markdown 由页面统一处理成「替换草稿」。
      final images = event.files
          .where((file) => FileConstants.isImage(file.name))
          .toList();
      if (images.isNotEmpty && !widget.uploading) {
        widget.onFilesDropped(images);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    DesktopDrop.instance.init();
    DesktopDrop.instance.addRawDropEventListener(_listener);
  }

  @override
  void dispose() {
    DesktopDrop.instance.removeRawDropEventListener(_listener);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasImage = widget.imageUrl != null && widget.imageUrl!.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '封面图',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (hasImage) _buildPreview(context) else _buildPicker(context),
      ],
    );
  }

  Widget _buildPicker(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final hint = FileConstants.imageExtensions.map((e) => '.$e').join(' / ');

    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: widget.enabled && !widget.uploading ? widget.onPick : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 132,
          decoration: BoxDecoration(
            color: _dragging
                ? scheme.primary.withValues(alpha: 0.06)
                : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: _dragging ? scheme.primary : scheme.outlineVariant,
              width: 1.2,
            ),
          ),
          child: Center(
            child: widget.uploading
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '封面图上传中…',
                        style: text.bodySmall?.copyWith(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.image_outlined,
                        size: 22,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        _dragging ? '松手设为封面' : '拖入或点击选择封面图',
                        style: text.bodySmall?.copyWith(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        hint,
                        style: text.bodySmall?.copyWith(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreview(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.network(
              widget.imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => ColoredBox(
                color: scheme.surfaceContainerLow,
                child: Center(
                  child: Text(
                    '预览加载失败',
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                widget.fileName ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
            TextButton(
              onPressed: widget.enabled && !widget.uploading
                  ? widget.onPick
                  : null,
              child: const Text('更换'),
            ),
            TextButton(
              onPressed: widget.enabled && !widget.uploading
                  ? widget.onClear
                  : null,
              child: const Text('移除'),
            ),
          ],
        ),
      ],
    );
  }
}
