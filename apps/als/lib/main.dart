import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_store.dart';
import 'state/auth_state.dart';
import 'state/pin_state.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 纸金浅色主题 → 系统栏图标一律深色（Android 15 edge-to-edge 兜底）
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark.copyWith(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.white,
  ));

  final tokenStore = TokenStore();
  final apiClient = ApiClient(tokenStore);
  final authState = AuthState(apiClient, tokenStore);
  final pinState = PinState(apiClient, tokenStore);
  // 启动恢复会话（不阻塞首帧）
  authState.bootstrap();
  pinState.refresh().then((_) {}, onError: (_) {});

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: apiClient),
        Provider<TokenStore>.value(value: tokenStore),
        ChangeNotifierProvider<AuthState>.value(value: authState),
        ChangeNotifierProvider<PinState>.value(value: pinState),
      ],
      child: const AlsApp(),
    ),
  );
}
