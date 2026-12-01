import 'package:tray_manager/tray_manager.dart';

import 'app_window.dart';

/// 系统托盘：左键点图标或菜单「显示主窗口」唤回窗口，菜单「退出」真正结束进程。
class AppTray {
  AppTray._();

  /// 安装托盘图标与菜单。任何一步失败都退化为普通窗口行为。
  static void install(AppWindow window) {
    try {
      final icon = TrayIcon.create();
      if (icon == null) return;

      final image = ImageAsset.fromAsset('assets/app_icon.png');
      if (image != null) icon.icon = image;
      icon.setTooltip('Markdown 发布器');

      final menu = Menu.create();
      if (menu != null) {
        final showItem = MenuItem.createWithLabelAndType(
          '显示主窗口',
          MenuItemType.normal,
        );
        showItem?.addListener((event) {
          if (event is MenuItemClickedEvent) window.showWindow();
        });

        final quitItem = MenuItem.createWithLabelAndType(
          '退出',
          MenuItemType.normal,
        );
        quitItem?.addListener((event) {
          if (event is MenuItemClickedEvent) window.quit();
        });

        menu.addItem(showItem);
        menu.addSeparator();
        menu.addItem(quitItem);

        icon.setContextMenu(menu);
        icon.setContextMenuTrigger(ContextMenuTrigger.rightClicked);
      }

      icon.addListener((event) {
        if (event is TrayIconClickedEvent ||
            event is TrayIconDoubleClickedEvent) {
          window.showWindow();
        }
      });
      icon.setVisible(true);

      window.markTrayReady();
    } catch (_) {
      // 托盘不可用时保持普通窗口，关闭按钮会直接退出。
    }
  }
}
