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
// DawnButton（主按钮浅金 48 / 次按钮白底 44 / 文字按钮 40）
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final motion = reduceMotion ? Duration.zero : const Duration(milliseconds: 180);
    // 主按钮默认 48 高；次按钮 44；文字按钮 40。sm/lg 显式覆盖。
    final height = switch ((widget.variant, widget.size)) {
      (DawnButtonVariant.primary, DawnButtonSize.md) => 48.0,
      (DawnButtonVariant.ghost, DawnButtonSize.md) => 40.0,
      (_, DawnButtonSize.sm) => 40.0,
      (_, DawnButtonSize.lg) => 48.0,
      _ => 44.0,
    };
    final padding = switch (widget.size) {
      DawnButtonSize.sm => const EdgeInsets.symmetric(horizontal: AppSpacing.smPlus),
      DawnButtonSize.md => const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      DawnButtonSize.lg => const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    };
    final fontSize = switch (widget.size) {
      DawnButtonSize.sm => 13.0,
      DawnButtonSize.md => 14.0,
      DawnButtonSize.lg => 15.0,
    };
    final primary = widget.variant == DawnButtonVariant.primary;
    late Color bg;
    late Color fg;
    Border? border;
    switch (widget.variant) {
      case DawnButtonVariant.primary:
        bg = AppColors.primaryButton;
        fg = AppColors.onPrimaryButton;
        border = Border.all(color: AppColors.primaryButtonBorder);
      case DawnButtonVariant.secondary:
        bg = AppColors.elevated;
        fg = AppColors.textPrimary;
        border = Border.all(color: AppColors.border);
      case DawnButtonVariant.ghost:
        bg = Colors.transparent;
        fg = AppColors.primaryStrong;
        border = null;
      case DawnButtonVariant.danger:
        bg = AppColors.dangerSoft;
        fg = AppColors.error;
        border = Border.all(color: AppColors.dangerBorder);
    }

    final content = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (widget.loading)
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (widget.icon != null)
          Icon(widget.icon, size: 18, color: fg),
        if (widget.loading || widget.icon != null) const SizedBox(width: AppSpacing.sm),
        Text(
          widget.label,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: primary ? FontWeight.w600 : FontWeight.w500,
            color: fg,
            letterSpacing: 0.2,
          ),
        ),
      ],
    );

    final button = AnimatedContainer(
      duration: motion,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: border,
      ),
      alignment: widget.expand ? Alignment.center : null,
      child: content,
    );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: AnimatedOpacity(
        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
        opacity: enabled || widget.loading ? 1 : 0.35,
        child: AnimatedScale(
          scale: _pressed && enabled ? 0.96 : 1,
          duration: motion,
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
    this.placeholder = '发消息…',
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedOpacity(
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      opacity: widget.enabled || widget.busy ? 1 : 0.45,
      child: AnimatedContainer(
        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        decoration: BoxDecoration(
          color: AppColors.elevated,
          borderRadius: BorderRadius.circular(AppRadius.input),
          border: Border.all(
            color: _focused ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.before != null) ...[
              widget.before!,
              const SizedBox(height: AppSpacing.sm),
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
                        constraints: const BoxConstraints(minHeight: 44),
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        hintText: widget.placeholder,
                        hintMaxLines: 1,
                        hintStyle: const TextStyle(fontSize: 14, color: AppColors.textMuted),
                      ),
                    ),
                  ),
                ),
                if (!widget.compact) ...[
                  const SizedBox(width: AppSpacing.xs),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.showAttach)
                        _ComposerRoundButton(
                          tooltip: '发送图片',
                          foreground: AppColors.textSecondary,
                          onTap: widget.enabled ? widget.onAttach : null,
                          icon: Icons.add,
                          iconSize: 18,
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
                ] else ...[
                  const SizedBox(width: AppSpacing.xs),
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
    required this.foreground,
    required this.onTap,
    required this.icon,
    this.iconSize = 18,
  });

  final String tooltip;
  final Color foreground;
  final VoidCallback? onTap;
  final IconData icon;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Icon(icon, size: iconSize, color: foreground),
            ),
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final circle = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: enabled ? AppColors.primaryButton : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.button),
        border: Border.all(
          color: enabled ? AppColors.primaryButtonBorder : AppColors.border,
        ),
      ),
      child: busy
          ? const Center(
              child: SizedBox(
                width: 9,
                height: 9,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.onPrimaryButton,
                    borderRadius: BorderRadius.all(Radius.circular(2)),
                  ),
                ),
              ),
            )
          : Icon(
              Icons.arrow_upward_rounded,
              size: 18,
              color: enabled ? AppColors.onPrimaryButton : AppColors.textMuted,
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
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (busy)
                const SizedBox(
                  width: 40,
                  height: 40,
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
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: widget.status == DawnToolStatus.run
                ? Center(
                    child: SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 1.6, color: iconColor),
                    ),
                  )
                : Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(width: AppSpacing.smPlus),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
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
              padding: const EdgeInsets.only(left: AppSpacing.sm),
              child: Text(widget.count, style: const TextStyle(fontSize: 12, color: AppColors.primaryStrong)),
            ),
          if (elapsed.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: AppSpacing.sm),
              child: Text(elapsed, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ),
          if (_expandable)
            AnimatedRotation(
              turns: _open ? 0.125 : -0.125,
              duration: const Duration(milliseconds: 220),
              child: const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textMuted),
            ),
        ],
      ),
    );

    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.borderSubtle)),
      ),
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
                      padding: const EdgeInsets.fromLTRB(34, 0, 4, 12),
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
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.code),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: AppFonts.mono(size: 10, color: AppColors.textMuted)),
          const SizedBox(height: AppSpacing.xs),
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
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (var i = 0; i < visible.length; i++)
          Material(
            color: AppColors.background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.tag),
              side: const BorderSide(color: AppColors.borderSubtle),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap == null ? null : () => onTap!(i),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.primary, width: 1.6),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          visible[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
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
