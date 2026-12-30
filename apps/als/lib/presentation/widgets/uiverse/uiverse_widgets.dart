import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

/// Uiverse.io 高收藏组件 Flutter 移植（MIT License）
///
/// 参考：
/// - Bouncing Balls Loader: https://uiverse.io/mobinkakei/grumpy-turtle-41
/// - Material Floating Label Input: https://uiverse.io/alexruix/slippery-snail-18
/// - Hover-expand Logout Button: https://uiverse.io/vinodjangid07/thin-duck-22
/// 颜色统一适配纸金 / 黄白奶油主题。

// ---------------------------------------------------------------------------
// UiverseBouncingDots（mobinkakei / grumpy-turtle-41）
// ---------------------------------------------------------------------------

class UiverseBouncingDots extends StatefulWidget {
  const UiverseBouncingDots({
    super.key,
    this.color = AppColors.primary,
    this.size = 10,
  });

  final Color color;
  final double size;

  @override
  State<UiverseBouncingDots> createState() => _UiverseBouncingDotsState();
}

class _UiverseBouncingDotsState extends State<UiverseBouncingDots>
    with SingleTickerProviderStateMixin {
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
    final dot = widget.size;
    final height = dot * 2.8;
    return Semantics(
      label: '加载中',
      child: SizedBox(
        width: dot * 5.8,
        height: height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = reduce ? 0.0 : _controller.value;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  _shadow(i, t, dot, height),
                  _ball(i, t, dot, height),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  double _phase(int i, double t) {
    final p = (t - i * 0.18) % 1.0;
    return p < 0 ? p + 1 : p;
  }

  Widget _ball(int i, double t, double dot, double height) {
    final p = _phase(i, t);
    final lift = math.sin(p * math.pi).clamp(0.0, 1.0);
    final y = (1 - lift) * (height - dot);
    return Positioned(
      left: i * dot * 1.9,
      top: y,
      child: Transform.scale(
        scaleX: 1 + lift * 0.55,
        scaleY: 1 - lift * 0.25,
        alignment: Alignment.bottomCenter,
        child: Container(
          width: dot,
          height: dot,
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(dot),
          ),
        ),
      ),
    );
  }

  Widget _shadow(int i, double t, double dot, double height) {
    final p = _phase(i, t);
    final lift = math.sin(p * math.pi).clamp(0.0, 1.0);
    return Positioned(
      left: i * dot * 1.9,
      top: height - dot * 0.28,
      child: Opacity(
        opacity: 0.4 - lift * 0.25,
        child: Transform.scale(
          scaleX: 1.45 - lift * 0.95,
          child: Container(
            width: dot,
            height: dot * 0.28,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(dot),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiverseFloatingField（alexruix / slippery-snail-18）
// ---------------------------------------------------------------------------

class UiverseFloatingField extends StatelessWidget {
  const UiverseFloatingField({
    super.key,
    required this.controller,
    required this.label,
    this.validator,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.autofillHints,
    this.onFieldSubmitted,
    this.maxLength,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<String>? autofillHints;
  final ValueChanged<String>? onFieldSubmitted;
  final int? maxLength;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      autofillHints: autofillHints,
      onFieldSubmitted: onFieldSubmitted,
      maxLength: maxLength,
      autofocus: autofocus,
      style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
      cursorColor: AppColors.primary,
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        counterText: '',
        errorStyle: const TextStyle(fontSize: 12, color: AppColors.error),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiverseLogoutButton（vinodjangid07 / thin-duck-22）
// ---------------------------------------------------------------------------

class UiverseLogoutButton extends StatelessWidget {
  const UiverseLogoutButton({
    super.key,
    required this.onPressed,
    this.label = '退出登录',
  });

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.smPlus,
              ),
              child: Row(
                children: [
                  const Icon(Icons.logout_rounded, size: 18, color: AppColors.error),
                  const SizedBox(width: AppSpacing.smPlus),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      fontWeight: FontWeight.w400,
                      color: AppColors.error,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiverseCtaButton（alexmaracinaru / empty-moose-12）
// From Uiverse.io by alexmaracinaru - https://uiverse.io/alexmaracinaru/empty-moose-12
// MIT License, Copyright (c) alexmaracinaru (Alex Maracinaru)
// 无箭头版本：文字 + 按下/悬停时下划线从左展开。
// ---------------------------------------------------------------------------

class UiverseCtaButton extends StatefulWidget {
  const UiverseCtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = AppColors.primaryStrong,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  State<UiverseCtaButton> createState() => _UiverseCtaButtonState();
}

class _UiverseCtaButtonState extends State<UiverseCtaButton> {
  bool _active = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : AppMotion.normal;
    final style = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w500,
      letterSpacing: 1,
      color: enabled ? widget.color : AppColors.textMuted,
    );
    final painter = TextPainter(
      text: TextSpan(text: widget.label, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final lineWidth = painter.width;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _active = true),
        onExit: (_) => setState(() => _active = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _active = true) : null,
          onTapUp: enabled ? (_) => setState(() => _active = false) : null,
          onTapCancel: enabled ? () => setState(() => _active = false) : null,
          onTap: widget.onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.label, maxLines: 1, softWrap: false, style: style),
                  const SizedBox(height: 4),
                  AnimatedScale(
                    scale: _active && enabled ? 1 : 0,
                    alignment: Alignment.centerLeft,
                    duration: duration,
                    curve: Curves.easeOut,
                    child: Container(
                      height: 2,
                      width: lineWidth,
                      color: widget.color,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
