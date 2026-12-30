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
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.border, width: 1.5),
    );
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
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        counterText: '',
        filled: true,
        fillColor: AppColors.elevated,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
        floatingLabelStyle: const TextStyle(
          color: AppColors.primaryStrong,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.error, width: 1.4),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.error, width: 1.6),
        ),
        errorStyle: const TextStyle(fontSize: 12, color: AppColors.error),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// UiverseLogoutButton（vinodjangid07 / thin-duck-22）
// ---------------------------------------------------------------------------

class UiverseLogoutButton extends StatefulWidget {
  const UiverseLogoutButton({
    super.key,
    required this.onPressed,
    this.label = '退出登录',
  });

  final VoidCallback onPressed;
  final String label;

  @override
  State<UiverseLogoutButton> createState() => _UiverseLogoutButtonState();
}

class _UiverseLogoutButtonState extends State<UiverseLogoutButton> {
  bool _hovered = false;
  bool _pressed = false;

  bool get _expanded => _hovered || _pressed;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: const Cubic(0.22, 1, 0.36, 1),
          width: _expanded ? 132 : 46,
          height: 46,
          decoration: BoxDecoration(
            color: _expanded ? AppColors.primaryDeep : AppColors.primaryStrong,
            borderRadius: BorderRadius.circular(40),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2E32260E),
                blurRadius: 12,
                offset: Offset(2, 2),
              ),
            ],
          ),
          clipBehavior: Clip.hardEdge,
          child: Stack(
            children: [
              const Positioned(
                left: 0,
                top: 0,
                width: 46,
                height: 46,
                child: Icon(Icons.logout_rounded, size: 18, color: Colors.white),
              ),
              Positioned(
                left: 46,
                top: 0,
                bottom: 0,
                width: 84,
                child: Center(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: _expanded ? 1 : 0,
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
