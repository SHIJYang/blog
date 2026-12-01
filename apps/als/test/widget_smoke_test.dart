import 'dart:convert';

import 'package:als/app.dart';
import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/presentation/auth/login_page.dart';
import 'package:als/state/auth_state.dart';
import 'package:als/state/pin_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 统一 UTF-8 JSON 响应（默认 latin1 会因中文报错）。
http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// M0 验收冒烟：登录页可交互、登录成功进壳、壳有三个 Tab。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget host(MockClient mock) {
    final store = TokenStore();
    final api = ApiClient(store, client: mock);
    final auth = AuthState(api, store)..bootstrap();
    final pin = PinState(api, store)..refresh().then((_) {}, onError: (_) {});
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<TokenStore>.value(value: store),
        ChangeNotifierProvider<AuthState>.value(value: auth),
        ChangeNotifierProvider<PinState>.value(value: pin),
      ],
      child: const AlsApp(),
    );
  }

  testWidgets('登录页渲染 + 空表单校验不发起请求', (tester) async {
    var loginCalled = false;
    await tester.pumpWidget(host(MockClient((request) async {
      if (request.url.path == '/api/auth/login') loginCalled = true;
      return jsonResponse({
        'code': 200,
        'message': 'ok',
        'data': {'token': 't', 'role': 'READER'},
      });
    })));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.text('念生'), findsOneWidget);

    // 直接点登录：表单校验拦住，不发请求
    await tester.tap(find.widgetWithText(ElevatedButton, '登录'));
    await tester.pump();
    expect(loginCalled, isFalse);
    expect(find.text('请输入用户名'), findsOneWidget);
  });

  testWidgets('登录成功后进入三 Tab 壳', (tester) async {
    await tester.pumpWidget(host(MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/auth/login') {
        return jsonResponse({
          'code': 200,
          'message': 'ok',
          'data': {'token': 'jwt-t', 'role': 'READER'},
        });
      }
      if (path == '/api/memory/pin/status') {
        return jsonResponse({
          'code': 200,
          'message': 'ok',
          'data': {'hasPin': false, 'locked': false, 'lockedUntil': '', 'unlocked': false},
        });
      }
      if (path == '/api/memory/stat') {
        return jsonResponse({
          'code': 200,
          'message': 'ok',
          'data': {'continueDays': 1, 'totalMemory': 0, 'chattingCount': 0},
        });
      }
      if (path == '/api/memory/timeline') {
        return jsonResponse({'code': 200, 'message': 'ok', 'data': []});
      }
      if (path == '/api/idea/board') {
        return jsonResponse({'code': 200, 'message': 'ok', 'data': []});
      }
      return jsonResponse({'code': 200, 'message': 'ok', 'data': null});
    })));
    await tester.pumpAndSettle();

    // 登录
    await tester.enterText(find.widgetWithText(TextFormField, '用户名'), 'sjy');
    await tester.enterText(find.widgetWithText(TextFormField, '密码'), 'secret');
    await tester.tap(find.widgetWithText(ElevatedButton, '登录'));
    await tester.pumpAndSettle();

    // 壳：拾光首页（空态文案）+ 三个导航项
    expect(find.textContaining('还没有记忆。'), findsOneWidget);
    expect(
      find.descendant(of: find.byType(NavigationBar), matching: find.text('念生')),
      findsOneWidget,
    );
    expect(find.text('我的'), findsOneWidget);

    Future<void> goTab(String label) async {
      final navBar = find.byType(NavigationBar);
      await tester.tap(find.descendant(of: navBar, matching: find.text(label)));
      await tester.pumpAndSettle();
    }

    // 切到念生
    await goTab('念生');
    expect(find.text('种一个想法'), findsOneWidget);

    // 切到我的（退出按钮在列表底部，滚动到可见）
    await goTab('我的');
    await tester.scrollUntilVisible(find.text('退出登录'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('退出登录'), findsOneWidget);
  });
}
