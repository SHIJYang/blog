import 'package:flutter/material.dart';

import 'app.dart';
import 'core/window/app_tray.dart';
import 'core/window/app_window.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final appWindow = AppWindow.attach();
  appWindow?.configure();
  appWindow?.applySize(AppWindow.restoringSize);

  runApp(App(appWindow: appWindow));

  // 托盘依赖已启动的 Flutter 窗口，放到首帧之后安装；
  // 装不上时关闭按钮会退化成直接退出，不会把窗口藏丢。
  if (appWindow != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AppTray.install(appWindow);
    });
  }
}
