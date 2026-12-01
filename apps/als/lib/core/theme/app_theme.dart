import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// 颜色 token —— 对齐 docs/design/theme.md（纸金 · 浅色唯一模式）。
///
/// 色板提取自 frontend 实际渲染样式（home/blog/index.vue 浅色变量块、
/// bloglistcard.vue、login/index.vue）；`frontend/src/styles/global.scss`
/// 是未被引入的死代码，不代表真实风格。
class AppColors {
  AppColors._();

  // 背景 / 表面（纸感三层：bg 米白 → surface 米黄 → elevated 纯白）
  static const Color background = Color(0xFFF8F6F1); // 米白页面底
  static const Color elevated = Color(0xFFFFFFFF); // 卡片 / 弹层
  static const Color surface = Color(0xFFF4F0E7); // 浅米黄面
  static const Color surfaceHover = Color(0xFFEFEADE); // surface 悬停

  // 文字（暖黑系）
  static const Color textPrimary = Color(0xFF232019);
  static const Color textSecondary = Color(0xFF6B675F);
  static const Color textMuted = Color(0xFFA29D92);
  static const Color textOnSurface = Color(0xFF6B675F);

  // 边框
  static const Color border = Color(0xFFE9E6E0);
  static const Color borderSubtle = Color(0xFFF1EEE8);
  static const Color borderStrong = Color(0xFFD8D2C4); // 加重描边（输入下划线等）
  static const Color borderHover = Color(0xFFB8860B); // 可交互聚焦 = 金

  // 品牌金
  static const Color primary = Color(0xFFB8860B); // 暗金：选中 / 标签 / 链接
  static const Color primaryStrong = Color(0xFF8A6109); // 深金：软金底上的文字
  static const Color primarySoft = Color(0xFFF5EFE0); // 软金底（chip / 选中内衬）
  static const Color primaryMedium = Color(0x3DB8860B); // 金 24%
  static const Color primaryDeep = Color(0xFF6E4E07); // 禁用底
  static const Color navActiveBg = Color(0x1AB8860B); // 金 10%（导航指示 / 选中底）

  // 墨色（主动作 CTA：黑方角按钮，见登录页范式）
  static const Color ink = Color(0xFF111111);
  static const Color inkHover = Color(0xFF333333);

  // 语义色
  static const Color success = Color(0xFF16A34A);
  static const Color warning = Color(0xFFD97706);
  static const Color error = Color(0xFFE53E3E);
  static const Color info = Color(0xFF64748B); // 纸金体系下用灰蓝

  // 品牌渐变（金 → 深金，135°；用于进度条 / 月份标记等点缀）
  static const Color gradientPink = Color(0xFFD9A93F); // 兼容旧名：浅金
  static const LinearGradient brandText = LinearGradient(
    begin: Alignment.bottomRight,
    end: Alignment.topLeft,
    colors: [primary, Color(0xFFD9A93F)],
  );
  static const LinearGradient brandButton = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primaryMedium, primary],
  );

  // 玻璃拟态（浮动元素）：白 78% + blur
  static const Color glass = Color(0xC7FFFFFF); // 白 78%
}

/// 字体族（frontend 同款三分法：衬线标题 / 衬线正文 / 等宽元数据）。
class AppFonts {
  AppFonts._();

  /// display / 标题：Georgia 优先（Win/Web 自带），中文回退思源宋体。
  static const String display = 'Georgia';
  static const List<String> displayFallback = ['Noto Serif SC', 'Source Serif 4', 'serif'];

  /// 阅读正文（日记 / 文章）。
  static const List<String> readingFallback = ['Source Serif 4', 'Noto Serif SC', 'Georgia'];

  /// 元数据（时间戳 / 编号 / 目录）。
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

  static TextStyle mono({double? size, Color? color, double? letterSpacing}) {
    return TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: monoFallback,
      fontSize: size,
      color: color,
      letterSpacing: letterSpacing ?? 0.4,
    );
  }
}

/// 间距 token：4px 基准，禁止任意值。
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
  static const double xxxl = 64;
}

/// 圆角 token：4 / 6 / 10 / 14 四档。
class AppRadius {
  AppRadius._();

  static const double code = 4;
  static const double button = 6;
  static const double card = 10;
  static const double dialog = 14;
}

/// 应用主题（纸金 · 浅色唯一模式，对齐 docs/design/theme.md）。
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

    final textTheme = base.textTheme.apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ).copyWith(
      // 每一级都必须显式给 color：无 color 的样式在 Material 之外（Scaffold 直下）
      // 会落到默认白色（2026-11-01 golden 截图实测：月份标题/日记白色）。
      // 标题一律衬线（编辑部风）
      headlineLarge: AppFonts.serif(40, weight: FontWeight.w400, color: AppColors.textPrimary),
      headlineMedium: AppFonts.serif(28, weight: FontWeight.w600, color: AppColors.textPrimary),
      headlineSmall: AppFonts.serif(22, weight: FontWeight.w600, color: AppColors.textPrimary),
      // UI 标题用无衬线
      titleLarge: const TextStyle(fontSize: 18, height: 1.4, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      titleMedium: const TextStyle(fontSize: 15, height: 1.45, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      titleSmall: const TextStyle(fontSize: 13, height: 1.45, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
      // 阅读正文衬线（日记 / 文章），行高放宽
      bodyLarge: const TextStyle(fontSize: 16, height: 1.75, color: AppColors.textPrimary)
          .copyWith(fontFamilyFallback: AppFonts.readingFallback),
      bodyMedium: const TextStyle(fontSize: 14, height: 1.6, color: AppColors.textPrimary),
      bodySmall: const TextStyle(fontSize: 13, height: 1.5, color: AppColors.textSecondary),
      // 元数据等宽（时间戳 / 编号）
      labelSmall: AppFonts.mono(size: 11, color: AppColors.textMuted),
      labelLarge: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
    );

    return base.copyWith(
      textTheme: textTheme,
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primaryMedium,
        selectionHandleColor: AppColors.primary,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, thickness: 1, space: 1),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        iconTheme: IconThemeData(color: AppColors.textSecondary),
        // Android 15 (targetSdk 36) 强制 edge-to-edge：状态栏图标必须显式给深色，
        // 否则默认白色图标压在米白纸底上看不见（2026-11-01 手机实测）
        systemOverlayStyle: SystemUiOverlayStyle(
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
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      // 编辑部风输入框：下划线式（对齐 frontend 登录页）
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
        border: _underline(AppColors.borderStrong),
        enabledBorder: _underline(AppColors.borderStrong),
        focusedBorder: _underline(AppColors.primary, width: 1.4),
        errorBorder: _underline(AppColors.error),
        focusedErrorBorder: _underline(AppColors.error, width: 1.4),
      ),
      // 主动作按钮：墨色方角（frontend 登录 CTA）
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.ink,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.ink.withValues(alpha: 0.5),
          disabledForegroundColor: Colors.white.withValues(alpha: 0.7),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.code)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 2.4),
        ),
      ),
      // 次级按钮：描边 + 暖灰字
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          side: const BorderSide(color: AppColors.border),
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: AppColors.textSecondary),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card)),
      ),
      // chip：软金底 + 深金字（frontend 标签 chip）
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: AppColors.primarySoft,
        side: const BorderSide(color: Colors.transparent),
        labelStyle: const TextStyle(fontSize: 12, color: AppColors.primaryStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.button)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.elevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.dialog),
          side: const BorderSide(color: AppColors.borderSubtle),
        ),
        titleTextStyle: AppFonts.serif(19, weight: FontWeight.w600, color: AppColors.textPrimary),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.elevated,
        contentTextStyle: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        actionTextColor: AppColors.primaryStrong,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColors.elevated,
        indicatorColor: AppColors.navActiveBg,
        selectedIconTheme: const IconThemeData(color: AppColors.primary),
        unselectedIconTheme: const IconThemeData(color: AppColors.textSecondary),
        selectedLabelTextStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primaryStrong),
        unselectedLabelTextStyle: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.elevated,
        indicatorColor: AppColors.navActiveBg,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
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
          textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 13)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.elevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.border),
        ),
        textStyle: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.elevated,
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
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(AppRadius.code)),
        textStyle: const TextStyle(fontSize: 12, color: Colors.white),
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }

  static UnderlineInputBorder _underline(Color color, {double width = 1}) {
    return UnderlineInputBorder(borderSide: BorderSide(color: color, width: width));
  }
}
