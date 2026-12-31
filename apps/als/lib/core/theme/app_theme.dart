import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// 颜色 token —— 对齐 docs/design/theme.md（纸金 · 浅色唯一模式）
///
/// 色板提取自 frontend 实际渲染样式（home/blog/index.vue 浅色变量块、
/// bloglistcard.vue、login/index.vue）；DawnUI 只用于动效与交互组件结构，
/// 颜色保持黄白奶油纸金主题。
class AppColors {
  AppColors._();

  // 背景 / 表面（纸感三层：bg 米白 → surface 米黄 → elevated 纯白）
  static const Color background = Color(0xFFF8F6F1);
  static const Color elevated = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF4F0E7);
  static const Color surfaceHover = Color(0xFFEFEADE);

  // 文字（暖黑系；textSecondary / textMuted 满足浅底 AA）
  static const Color textPrimary = Color(0xFF232019);
  static const Color textSecondary = Color(0xFF625D54);
  static const Color textMuted = Color(0xFF6E685D);
  static const Color textOnSurface = Color(0xFF625D54);

  // 边框
  static const Color border = Color(0xFFE9E6E0);
  static const Color borderSubtle = Color(0xFFF1EEE8);
  static const Color borderStrong = Color(0xFFD8D2C4);
  static const Color borderHover = Color(0xFFB8860B);

  // 品牌金
  static const Color primary = Color(0xFFB8860B);
  static const Color primaryStrong = Color(0xFF8A6109);
  static const Color primarySoft = Color(0xFFF5EFE0);
  static const Color primaryMedium = Color(0x3DB8860B);
  static const Color primaryDeep = Color(0xFF6E4E07);
  static const Color navActiveBg = Color(0x1AB8860B);

  // 浅金主按钮（对齐 frontend Ui Button primary）
  static const Color primaryButton = Color(0xFFDFC070);
  static const Color primaryButtonHover = Color(0xFFD2AF58);
  static const Color primaryButtonBorder = Color(0xFFBD953D);
  static const Color onPrimaryButton = Color(0xFF382805);

  // 兼容旧引用（不再用于主按钮）
  static const Color ink = Color(0xFF111111);
  static const Color inkHover = Color(0xFF333333);

  // 语义色（浅底 AA 对比度）
  static const Color success = Color(0xFF2F7D45);
  static const Color warning = Color(0xFF9A5B08);
  static const Color error = Color(0xFFB43224);
  static const Color info = Color(0xFF5F6B7A);

  // 表面叠加 / 详情色
  static const Color surfaceWarm = Color(0xFFFDFBF4);
  static const Color onAccent = Color(0xFFFFFAF0);
  static const Color dangerSoft = Color(0x14B43224);
  static const Color dangerBorder = Color(0x40B43224);
  // 纸页只用单色表面与细线，不使用渐变、发光或彩色投影。
  static const Color tooltipBg = Color(0xFF4C3A14);
  static const Color glass = Color(0xC7FFFFFF);
}

/// 字体族（frontend 同款三分法：衬线标题 / 衬线正文 / 等宽元数据）
class AppFonts {
  AppFonts._();

  static const String display = 'Georgia';
  static const List<String> displayFallback = ['Noto Serif SC', 'Source Serif 4', 'serif'];
  static const List<String> readingFallback = ['Source Serif 4', 'Noto Serif SC', 'Georgia'];
  static const List<String> monoFallback = ['JetBrains Mono', 'Fira Code', 'Consolas'];

  static TextStyle serif(double size, {FontWeight? weight, double? letterSpacing, Color? color, double? height}) {
    return TextStyle(
      fontFamily: display,
      fontFamilyFallback: displayFallback,
      fontSize: size,
      fontWeight: weight ?? FontWeight.w400,
      letterSpacing: letterSpacing ?? -0.02 * size,
      color: color,
      height: height,
    );
  }

  static TextStyle mono({double? size, Color? color, double? letterSpacing, double? height}) {
    return TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: size,
      color: color,
      letterSpacing: letterSpacing ?? 0.4,
      height: height,
    );
  }
}

/// 间距 token（4/8/12/16/24/32/48，只用这七档）
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double smPlus = 12;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  /// 兼容旧名；规范上限 48，不再使用 64。
  static const double xxxl = 48;
}

/// 圆角 token：按组件层级区分（小标签 6 / 按钮与输入 10 / 卡片 12 / 页面容器与弹层 16）
class AppRadius {
  AppRadius._();

  static const double code = 4;
  static const double tag = 6;
  static const double button = 10;
  static const double input = 10;
  static const double card = 12;
  static const double dialog = 16;

  /// 旧胶囊圆角；新设计不再使用，仅保留兼容引用。
  static const double pill = 999;
}

/// 版面栅格 token：统一断点、内容宽度、页边距与 11 栅格列数。
///
/// 页面内容一律居中在 [wide] / [reading] / [narrow] / [form] 四档宽度内，
/// 横向间距取 [gutter]（16），元素对齐到 4 的倍数栅格。
class AppLayout {
  AppLayout._();

  static const double breakpoint = 900;
  static const double wide = 880;
  static const double reading = 760;
  static const double narrow = 560;
  static const double form = 400;
  static const double gutter = AppSpacing.md;
  static const int columns = 11;
  static const double columnGap = AppSpacing.sm;
}

/// 全局滚动行为：统一滚动条样式，并在桌面端始终预留滚动条槽位，
/// 避免滚动条出现/消失时页面内容左右跳动。
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    if (axisDirectionToAxis(details.direction) != Axis.vertical) {
      return child;
    }
    final platform = getPlatform(context);
    final desktop = platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux ||
        platform == TargetPlatform.macOS;
    if (!desktop) return child;
    return Scrollbar(
      controller: details.controller,
      interactive: true,
      thickness: 4,
      radius: const Radius.circular(2),
      // 右侧槽位 = 4px 滚动条 + 8px 留白，常驻不随内容高度变化。
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.smPlus),
        child: child,
      ),
    );
  }
}

/// 11 栅格行：一行最多 11 列，子项按 [span] 跨列，列间距固定为 8。
/// 页面上的并排分组统一用它对齐，避免各页手写比例。
class AppGridRow extends StatelessWidget {
  const AppGridRow({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  final List<AppGridItem> children;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) {
    assert(
      children.fold<int>(0, (sum, item) => sum + item.span) == AppLayout.columns,
      'AppGridRow 子项 span 之和必须等于 ${AppLayout.columns}',
    );
    final row = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      final item = children[i];
      row.add(Expanded(flex: item.span, child: item.child));
      if (i != children.length - 1) {
        row.add(const SizedBox(width: AppLayout.columnGap));
      }
    }
    return Row(crossAxisAlignment: crossAxisAlignment, children: row);
  }
}

class AppGridItem {
  const AppGridItem({required this.span, required this.child});

  final int span;
  final Widget child;
}

/// 交互动效时长 token（统一节奏，减少散落魔法数字）。
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 180);
  static const Duration normal = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 500);
}

/// 应用主题（纸金 · 浅色唯一模式；动效由 DawnUI 组件提供）
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    final scheme = ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.primaryStrong,
      onSecondary: Colors.white,
      surface: AppColors.elevated,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
      onError: Colors.white,
      outline: AppColors.border,
      outlineVariant: AppColors.borderSubtle,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
    );

    final textTheme = base.textTheme
        .apply(bodyColor: AppColors.textPrimary, displayColor: AppColors.textPrimary)
        .copyWith(
          headlineLarge: AppFonts.serif(34, weight: FontWeight.w500, color: AppColors.textPrimary, height: 1.25),
          headlineMedium: AppFonts.serif(28, weight: FontWeight.w600, color: AppColors.textPrimary, height: 1.3),
          headlineSmall: AppFonts.serif(21, weight: FontWeight.w600, color: AppColors.textPrimary, height: 1.35),
          titleLarge: AppFonts.serif(19, weight: FontWeight.w600, color: AppColors.textPrimary, height: 1.35),
          titleMedium: const TextStyle(fontSize: 15, height: 1.45, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          titleSmall: const TextStyle(
            fontSize: 12,
            height: 1.4,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: AppColors.textSecondary,
          ),
          bodyLarge: const TextStyle(fontSize: 15, height: 1.6, color: AppColors.textPrimary)
              .copyWith(fontFamilyFallback: AppFonts.readingFallback),
          bodyMedium: const TextStyle(fontSize: 15, height: 1.6, color: AppColors.textPrimary),
          bodySmall: const TextStyle(fontSize: 14, height: 1.55, color: AppColors.textSecondary),
          labelSmall: AppFonts.mono(size: 12, color: AppColors.textMuted, height: 1.4),
          labelLarge: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
        );

    return base.copyWith(
      textTheme: textTheme,
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primaryMedium,
        selectionHandleColor: AppColors.primary,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.borderSubtle, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: 56,
        titleTextStyle: AppFonts.serif(19, weight: FontWeight.w600, color: AppColors.textPrimary),
        iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
        actionsIconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
          systemNavigationBarColor: AppColors.background,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.elevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.elevated,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 48),
        labelStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
        floatingLabelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 15),
        helperStyle: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        errorStyle: const TextStyle(fontSize: 12, color: AppColors.error),
        errorMaxLines: 2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        prefixIconColor: AppColors.textMuted,
        suffixIconColor: AppColors.textMuted,
        border: _roundedInput(AppColors.border),
        enabledBorder: _roundedInput(AppColors.border),
        focusedBorder: _roundedInput(AppColors.primary),
        errorBorder: _roundedInput(AppColors.error),
        focusedErrorBorder: _roundedInput(AppColors.error),
        disabledBorder: _roundedInput(AppColors.borderSubtle),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryButton,
          foregroundColor: AppColors.onPrimaryButton,
          disabledBackgroundColor: AppColors.primaryButton.withValues(alpha: 0.45),
          disabledForegroundColor: AppColors.onPrimaryButton.withValues(alpha: 0.55),
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
            side: const BorderSide(color: AppColors.primaryButtonBorder),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return Colors.transparent;
            return AppColors.primaryButtonHover.withValues(alpha: 0.55);
          }),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primaryButton,
          foregroundColor: AppColors.onPrimaryButton,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
            side: const BorderSide(color: AppColors.primaryButtonBorder),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: AppColors.elevated,
          side: const BorderSide(color: AppColors.border),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ).copyWith(
          overlayColor: WidgetStateProperty.all(AppColors.primarySoft),
          side: WidgetStateProperty.resolveWith((states) => BorderSide(
                color: states.contains(WidgetState.hovered) || states.contains(WidgetState.pressed)
                    ? AppColors.primary
                    : AppColors.border,
              )),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryStrong,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          minimumSize: const Size(44, 44),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.button),
          ),
        ),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        activeTrackColor: AppColors.primary,
        inactiveTrackColor: AppColors.border,
        thumbColor: AppColors.primary,
        overlayColor: AppColors.primary.withValues(alpha: 0.12),
        valueIndicatorColor: AppColors.primaryStrong,
        valueIndicatorTextStyle: const TextStyle(fontSize: 12, color: AppColors.onAccent),
        trackHeight: 3,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primaryButton,
        foregroundColor: AppColors.onPrimaryButton,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: const BorderSide(color: AppColors.primaryButtonBorder),
        ),
        extendedTextStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.2),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.surface,
        side: const BorderSide(color: AppColors.borderSubtle),
        labelStyle: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w400),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tag)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.elevated,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        titleTextStyle: AppFonts.serif(19, weight: FontWeight.w600, color: AppColors.textPrimary),
        contentTextStyle: const TextStyle(fontSize: 14, height: 1.6, color: AppColors.textSecondary),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.elevated,
        modalBackgroundColor: AppColors.elevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.dialog)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.elevated,
        contentTextStyle: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
        actionTextColor: AppColors.primaryStrong,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      tabBarTheme: const TabBarThemeData(
        labelColor: AppColors.primaryStrong,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.primary,
        dividerColor: AppColors.borderSubtle,
        labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w400),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColors.background,
        indicatorColor: AppColors.navActiveBg,
        selectedIconTheme: const IconThemeData(color: AppColors.primary, size: 22),
        unselectedIconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
        selectedLabelTextStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primaryStrong),
        unselectedLabelTextStyle: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.elevated,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: AppColors.navActiveBg,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 22,
              color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w400,
              color: states.contains(WidgetState.selected) ? AppColors.primaryStrong : AppColors.textSecondary,
            )),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStateProperty.all(const BorderSide(color: AppColors.border)),
          shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button))),
          textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.elevated,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        textStyle: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: AppColors.elevated,
        surfaceTintColor: Colors.transparent,
        headerForegroundColor: AppColors.textPrimary,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.surface,
        circularTrackColor: AppColors.surface,
      ),
      scrollbarTheme: base.scrollbarTheme.copyWith(
        thickness: WidgetStateProperty.all(4),
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.hovered) ? AppColors.textSecondary : AppColors.textMuted,
        ),
        radius: const Radius.circular(2),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: AppColors.tooltipBg, borderRadius: BorderRadius.circular(AppRadius.tag)),
        textStyle: const TextStyle(fontSize: 12, color: AppColors.onAccent),
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }

  static OutlineInputBorder _roundedInput(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
