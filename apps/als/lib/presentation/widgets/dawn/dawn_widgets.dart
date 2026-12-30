import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// DawnUI 组件 Flutter 本地化组件集
///
/// Required Notice: Copyright 2026 清晨方白晓 (Fang Baixiao in the morning)
/// DawnUI is licensed under PolyForm Noncommercial License 1.0.0:
/// https://mcp.csuyincs.dpdns.org/LICENSE.md
/// 参考组件：follow-button / prompt-composer / tool-call / memory-chips / newton-dots。

const _dawnSpring = Cubic(0.34, 1.56, 0.64, 1);
const _dawnOut = Cubic(0.2, 0.8, 0.2, 1);

// ---------------------------------------------------------------------------
// DawnButton（Follow Button / 胶囊按钮）
// ---------------------------------------------------------------------------

enum DawnButtonVariant { primary, secondary, ghost, danger }

enum DawnButtonSize { sm, md, lg }

class DawnButton extends StatefulWidget {
  const DawnButton({
    super.key,
    required this.label,
    this.onPressed,
    this.variant = DawnButtonVariant.primary,
    this.size = DawnButtonSize.md,
    this.loading = false,
    this.icon,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final DawnButtonVariant variant;
  final DawnButtonSize size;
  final bool loading;
  final IconData? icon;
  final bool expand;

  @override
  State<DawnButton> createState() => _DawnButtonState();
}

class _DawnButtonState extends State<DawnButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.loading;
    final height = switch (widget.size) {
      DawnButtonSize.sm => 30.0,
      DawnButtonSize.md => 38.0,
      DawnButtonSize.lg => 46.0,
    };
    final padding = switch (widget.size) {
      DawnButtonSize.sm => const EdgeInsets.symmetric(horizontal: 13),
      DawnButtonSize.md => const EdgeInsets.symmetric(horizontal: 18),
      DawnButtonSize.lg => const EdgeInsets.symmetric(horizontal: 22),
    };
    final fontSize = switch (widget.size) {
      DawnButtonSize.sm => 12.0,
      DawnButtonSize.md => 14.0,
      DawnButtonSize.lg => 15.0,
    };
    late Color bg;
    late Color fg;
    Border? border;
    switch (widget.variant) {
      case DawnButtonVariant.primary:
        bg = AppColors.ink;
        fg = const Color(0xFFFBF8F1);
      case DawnButtonVariant.secondary:
        bg = AppColors.elevated;
        fg = AppColors.textPrimary;
        border = Border.all(color: AppColors.border);
      case DawnButtonVariant.ghost:
        bg = Colors.transparent;
        fg = AppColors.textSecondary;
        border = Border.all(color: AppColors.border);
      case DawnButtonVariant.danger:
        bg = const Color(0x14B4452F);
        fg = AppColors.error;
        border = Border.all(color: const Color(0x40B4452F));
    }

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (widget.icon != null)
          Icon(widget.icon, size: 16, color: fg),
        if (widget.loading || widget.icon != null) const SizedBox(width: 7),
        Text(
          widget.label,
          style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: fg),
        ),
      ],
    );

    final button = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: border,
      ),
      alignment: widget.expand ? Alignment.center : null,
      child: content,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 180),
        opacity: enabled || widget.loading ? 1 : 0.35,
        child: AnimatedScale(
          scale: _pressed && enabled ? 0.96 : 1,
          duration: const Duration(milliseconds: 220),
          curve: _dawnSpring,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
            onTap: enabled ? widget.onPressed : null,
            child: button,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DawnNewtonDots（Newton Dots loader）
// ---------------------------------------------------------------------------

class DawnNewtonDots extends StatefulWidget {
  const DawnNewtonDots({super.key, this.size = 5, this.color = AppColors.primary});

  final double size;
  final Color color;

  @override
  State<DawnNewtonDots> createState() => _DawnNewtonDotsState();
}

class _DawnNewtonDotsState extends State<DawnNewtonDots> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.of(context).disableAnimations;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = reduce ? 0.0 : _controller.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: List.generate(4, (i) {
            final phase = (t - i * 0.12) % 1;
            final lift = math.sin(phase * math.pi * 2).clamp(0.0, 1.0);
            return Padding(
              padding: EdgeInsets.only(right: i == 3 ? 0 : 4),
              child: Transform.translate(
                offset: Offset(0, -lift * 8),
                child: Opacity(
                  opacity: 0.55 + lift * 0.45,
                  child: Container(
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// DawnPromptComposer（AI Prompt Composer）
// ---------------------------------------------------------------------------

class DawnPromptComposer extends StatefulWidget {
  const DawnPromptComposer({
    super.key,
    required this.controller,
    this.focusNode,
    this.busy = false,
    this.enabled = true,
    this.modelLabel = '',
    this.hint = 'Enter 发送 · Shift+Enter 换行',
    this.placeholder = '说点什么…',
    this.onSend,
    this.onStop,
    this.onAttach,
    this.showAttach = false,
    this.compact = false,
    this.autofocus = false,
    this.before,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool busy;
  final bool enabled;
  final String modelLabel;
  final String hint;
  final String placeholder;
  final ValueChanged<String>? onSend;
  final VoidCallback? onStop;
  final VoidCallback? onAttach;
  final bool showAttach;
  final bool compact;
  final bool autofocus;
  final Widget? before;

  @override
  State<DawnPromptComposer> createState() => _DawnPromptComposerState();
}

class _DawnPromptComposerState extends State<DawnPromptComposer> {
  FocusNode? _ownedFocus;
  FocusNode get _focus => widget.focusNode ?? (_ownedFocus ??= FocusNode());
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
    widget.controller.addListener(_onText);
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant DawnPromptComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onText);
      widget.controller.addListener(_onText);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      _focus.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    widget.controller.removeListener(_onText);
    _ownedFocus?.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (mounted && _focused != _focus.hasFocus) {
      setState(() => _focused = _focus.hasFocus);
    }
  }

  void _onText() {
    if (mounted) setState(() {});
  }

  void _submit() {
    final text = widget.controller.text.trim();
    if (text.isEmpty || widget.busy || !widget.enabled) return;
    widget.onSend?.call(text);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      _submit();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final canSend = widget.enabled && widget.controller.text.trim().isNotEmpty;
    final goEnabled = widget.busy || canSend;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: widget.enabled || widget.busy ? 1 : 0.45,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        decoration: BoxDecoration(
          color: AppColors.elevated,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _focused ? AppColors.primary : AppColors.border),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14502E0A),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.before != null) ...[
              widget.before!,
              const SizedBox(height: 6),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Focus(
                    onKeyEvent: _onKey,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focus,
                      enabled: widget.enabled,
                      minLines: 1,
                      maxLines: 4,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 20 / 14,
                        color: AppColors.textPrimary,
                      ),
                      cursorColor: AppColors.primary,
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        hintText: widget.placeholder,
                        hintStyle: const TextStyle(fontSize: 14, color: AppColors.textMuted),
                      ),
                    ),
                  ),
                ),
                if (!widget.compact) ...[
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.showAttach)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _ComposerRoundButton(
                                tooltip: '发送图片',
                                size: 26,
                                background: AppColors.surface,
                                foreground: AppColors.textSecondary,
                                onTap: widget.enabled ? widget.onAttach : null,
                                icon: Icons.add,
                                iconSize: 16,
                              ),
                            ),
                          if (widget.modelLabel.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                color: AppColors.primarySoft,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                widget.modelLabel,
                                style: const TextStyle(fontSize: 11, color: AppColors.primaryStrong),
                              ),
                            ),
                          _ComposerSendButton(
                            busy: widget.busy,
                            enabled: goEnabled,
                            onTap: widget.enabled || widget.busy
                                ? (widget.busy ? widget.onStop : _submit)
                                : null,
                          ),
                        ],
                      ),
                      if (widget.hint.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 3, right: 2),
                          child: Text(
                            widget.hint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
                          ),
                        ),
                    ],
                  ),
                ] else ...[
                  const SizedBox(width: 8),
                  _ComposerSendButton(
                    busy: widget.busy,
                    enabled: goEnabled,
                    onTap: widget.enabled || widget.busy
                        ? (widget.busy ? widget.onStop : _submit)
                        : null,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ComposerRoundButton extends StatelessWidget {
  const _ComposerRoundButton({
    required this.tooltip,
    required this.size,
    required this.background,
    required this.foreground,
    required this.onTap,
    required this.icon,
    this.iconSize = 18,
  });

  final String tooltip;
  final double size;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;
  final IconData icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: iconSize, color: foreground),
          ),
        ),
      ),
    );
  }
}

class _ComposerSendButton extends StatelessWidget {
  const _ComposerSendButton({required this.busy, required this.enabled, required this.onTap});

  final bool busy;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final circle = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: enabled ? AppColors.ink : AppColors.surface,
        shape: BoxShape.circle,
      ),
      child: busy
          ? const Center(
              child: SizedBox(
                width: 9,
                height: 9,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFFBF8F1),
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
            )
          : Icon(
              Icons.arrow_upward_rounded,
              size: 17,
              color: enabled ? const Color(0xFFFBF8F1) : AppColors.textMuted,
            ),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: busy ? '停止生成' : '发送',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (busy)
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                ),
              circle,
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DawnToolCallTile（AI Tool Call）
// ---------------------------------------------------------------------------

enum DawnToolStatus { run, done, error }

class DawnToolCallTile extends StatefulWidget {
  const DawnToolCallTile({
    super.key,
    required this.name,
    this.label = '',
    this.detail = '',
    this.count = '',
    this.elapsedMs = 0,
    this.status = DawnToolStatus.done,
    this.rawRequest,
    this.rawResponse,
  });

  final String name;
  final String label;
  final String detail;
  final String count;
  final int elapsedMs;
  final DawnToolStatus status;
  final Object? rawRequest;
  final Object? rawResponse;

  @override
  State<DawnToolCallTile> createState() => _DawnToolCallTileState();
}

class _DawnToolCallTileState extends State<DawnToolCallTile> {
  bool _open = false;

  static const _labels = {
    'search_memories': '检索记忆',
    'list_recent_memories': '近期记忆',
    'search_ideas': '检索想法',
  };

  bool get _expandable => widget.rawRequest != null || widget.rawResponse != null;

  String _pretty(Object? value) {
    if (value == null) return '';
    if (value is String) return value;
    try {
      return const JsonEncoder.withIndent('  ').convert(value);
    } catch (_) {
      return value.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.label.isNotEmpty ? widget.label : (_labels[widget.name] ?? widget.name);
    final elapsed = widget.status == DawnToolStatus.run || widget.elapsedMs <= 0
        ? ''
        : '${(widget.elapsedMs / 1000).toStringAsFixed(1)}s';
    final icon = switch (widget.status) {
      DawnToolStatus.error => Icons.close_rounded,
      DawnToolStatus.run => Icons.sync_rounded,
      DawnToolStatus.done => Icons.check_rounded,
    };
    final iconColor = switch (widget.status) {
      DawnToolStatus.error => AppColors.error,
      DawnToolStatus.run => AppColors.primary,
      DawnToolStatus.done => AppColors.primaryStrong,
    };

    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(8)),
            alignment: Alignment.center,
            child: widget.status == DawnToolStatus.run
                ? SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 1.6, color: iconColor),
                  )
                : Icon(icon, size: 15, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                if (widget.detail.isNotEmpty)
                  Text(
                    widget.detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.mono(size: 11.5, color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
          if (widget.count.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(widget.count, style: const TextStyle(fontSize: 12, color: AppColors.primaryStrong)),
            ),
          if (elapsed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(elapsed, style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
            ),
          if (_expandable)
            AnimatedRotation(
              turns: _open ? 0.125 : -0.125,
              duration: const Duration(milliseconds: 220),
              child: const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textMuted),
            ),
        ],
      ),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: AppColors.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _expandable ? () => setState(() => _open = !_open) : null,
              child: row,
            ),
          ),
          if (_expandable)
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              curve: _dawnOut,
              child: !_open
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.rawRequest != null) _rawBlock('request', _pretty(widget.rawRequest)),
                          if (widget.rawResponse != null) _rawBlock('response', _pretty(widget.rawResponse)),
                        ],
                      ),
                    ),
            ),
        ],
      ),
    );
  }

  Widget _rawBlock(String label, String content) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AppFonts.mono(size: 10, color: AppColors.textMuted)),
          const SizedBox(height: 4),
          Text(content, style: AppFonts.mono(size: 11, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// DawnMemoryChips（AI Memory Chips）
// ---------------------------------------------------------------------------

class DawnMemoryChipData {
  const DawnMemoryChipData({required this.title, this.snippet = ''});

  final String title;
  final String snippet;
}

class DawnMemoryChips extends StatelessWidget {
  const DawnMemoryChips({
    super.key,
    required this.items,
    this.label = '记忆',
    this.onTap,
  });

  final List<DawnMemoryChipData> items;
  final String label;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final visible = items.take(3).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < visible.length; i++)
          Material(
            color: AppColors.elevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: AppColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap == null ? null : () => onTap!(i),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.primary, width: 1.8),
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          visible[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// DawnSheetHandle（Bottom Sheet 顶部拖拽条）
// ---------------------------------------------------------------------------

class DawnSheetHandle extends StatelessWidget {
  const DawnSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 34,
        height: 4,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.textMuted.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }
}
