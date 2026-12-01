import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

/// 桌面窗口封装：无边框悬浮窗、置顶、按阶段切换尺寸、关闭收进托盘。
///
/// 只在真正的桌面进程里 attach 成功；widget 测试里没有平台窗口，
/// 页面拿到 null 后会跳过所有窗口操作，纯 UI 逻辑照常可测。
class AppWindow {
  AppWindow._(this._window);

  final Window _window;

  /// 置顶开关状态，供标题栏的图钉按钮订阅。
  final ValueNotifier<bool> pinned = ValueNotifier<bool>(true);

  /// 紧凑投放态：只留投放区，随时待命。
  static const Size compactSize = Size(420, 300);

  /// 登录态：比投放态高一点，容纳表单与错误提示。
  static const Size loginSize = Size(420, 400);

  /// 发布完成态。
  static const Size doneSize = Size(400, 330);

  /// 启动恢复登录态。
  static const Size restoringSize = Size(380, 240);

  /// 编辑态：左右分栏。
  static const Size expandedSize = Size(1120, 780);

  ListenerId? _closeListenerId;
  bool _trayReady = false;

  /// 绑定当前窗口；拿不到窗口（测试环境 / 非桌面端）返回 null。
  static AppWindow? attach() {
    try {
      Window? window = WindowManager.instance.getCurrent();
      if (window == null) {
        final all = WindowManager.instance.getAll();
        if (all.isNotEmpty) window = all.first;
      }
      return window == null ? null : AppWindow._(window);
    } catch (_) {
      return null;
    }
  }

  /// 启动时一次性配置：隐藏原生标题栏、置顶、圆角、最小尺寸、拦截关闭。
  void configure() {
    try {
      _window.titleBarStyle = TitleBarStyle.hidden;
      _window.isWindowControlButtonsVisible = false;
      _window.hasShadow = true;
      _window.minimumSize = const Size(360, 240).toNative();
      _window.isAlwaysOnTop = true;
      if (Window.isCornerPreferenceSupported()) {
        _window.setCornerPreference(WindowCornerPreference.round);
      }
      _closeListenerId = _window.addListener((event) {
        if (event is WindowCloseRequestedEvent) {
          event.request.cancel();
          hideToTray();
        }
      });
    } catch (_) {
      // 窗口能力不可用时保持普通窗口行为，不影响应用启动。
    }
  }

  /// 切换到目标尺寸并居中，让迷你窗与编辑窗都在视线中心。
  void applySize(Size size) {
    try {
      _window.setSize(size.toNative(), false);
      _window.center();
    } catch (_) {
      // 忽略非桌面环境下的窗口调用。
    }
  }

  void togglePinned() {
    try {
      final next = !_window.isAlwaysOnTop;
      _window.isAlwaysOnTop = next;
      pinned.value = next;
    } catch (_) {
      // 忽略非桌面环境下的窗口调用。
    }
  }

  void minimize() {
    try {
      _window.minimize();
    } catch (_) {
      // 忽略非桌面环境下的窗口调用。
    }
  }

  void startDragging() {
    try {
      _window.startDragging();
    } catch (_) {
      // 忽略非桌面环境下的窗口调用。
    }
  }

  /// 托盘安装成功后由 [AppTray] 标记；未装托盘时关闭按钮直接退出，
  /// 避免窗口藏起来却没有任何入口找回来。
  void markTrayReady() {
    _trayReady = true;
  }

  void hideToTray() {
    if (!_trayReady) {
      quit();
      return;
    }
    try {
      _window.hide();
    } catch (_) {
      // 忽略非桌面环境下的窗口调用。
    }
  }

  void showWindow() {
    try {
      _window.show();
      _window.focus();
    } catch (_) {
      // 忽略非桌面环境下的窗口调用。
    }
  }

  /// 真正退出应用：先摘掉关闭拦截，再关闭窗口。
  void quit() {
    try {
      final id = _closeListenerId;
      if (id != null) {
        _window.removeListener(id);
        _closeListenerId = null;
      }
      _window.close();
    } catch (_) {
      // 忽略非桌面环境下的窗口调用。
    }
  }
}
