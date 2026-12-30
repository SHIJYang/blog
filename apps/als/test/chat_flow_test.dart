import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/presentation/shiguang/memory_detail_page.dart';
import 'package:als/presentation/shiguang/shiguang_home_page.dart';
import 'package:als/state/auth_state.dart';
import 'package:als/state/pin_state.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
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

/// 测试用文件选择器：返回一张内存图片，不弹系统对话框。
class FakeFileSelector extends FileSelectorPlatform {
  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    return XFile.fromData(
      utf8.encode('fake-image-bytes'),
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
    );
  }

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async =>
      const [];

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async =>
      null;

  @override
  Future<String?> getDirectoryPath({
    String? initialDirectory,
    String? confirmButtonText,
  }) async =>
      null;

  @override
  Future<List<String>> getDirectoryPaths({
    String? initialDirectory,
    String? confirmButtonText,
  }) async =>
      const [];
}

/// 照片记忆与 AI 对话流（对齐 Android MainActivity / ChatFragment）：
/// 1. 首页照片入口 → 上传创建 → 直进对话页（开场白可见）。
/// 2. 对话发送 → 直接请求 → 打字机显现回复。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FileSelectorPlatform.instance = FakeFileSelector();
  });

  Widget host(MockClient mock, Widget page) {
    final store = TokenStore();
    final api = ApiClient(store, client: mock);
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<TokenStore>.value(value: store),
        ChangeNotifierProvider<AuthState>.value(value: AuthState(api, store)..bootstrap()),
        ChangeNotifierProvider<PinState>.value(value: PinState(api, store)),
      ],
      child: MaterialApp(home: page),
    );
  }

  MockClient memoryApiMock({
    Map<String, Object Function(http.BaseRequest request)?> overrides = const {},
  }) {
    return MockClient((request) async {
      final path = request.url.path;
      final override = overrides[path];
      if (override != null) return override(request) as http.Response;

      if (path == '/api/memory/pin/status') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'hasPin': false, 'locked': false, 'lockedUntil': '', 'unlocked': false},
        });
      }
      if (path == '/api/memory/stat') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'continueDays': 1, 'totalMemory': 0, 'chattingCount': 0},
        });
      }
      if (path == '/api/memory/timeline') {
        return jsonResponse({'code': 200, 'message': 'ok', 'data': []});
      }
      return jsonResponse({'code': 200, 'message': 'ok', 'data': null});
    });
  }

  testWidgets('照片入口：上传创建后直进对话页', (tester) async {
    var createCalled = false;
    await tester.pumpWidget(host(memoryApiMock(overrides: {
      '/api/memory/create': (request) {
        createCalled = true;
        // multipart：POST /api/memory/create
        expect(request.method, 'POST');
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'id': 77, 'kind': 1, 'status': 1, 'privacy': 1},
        });
      },
      '/api/memory/detail': (request) {
        expect(request.url.queryParameters['memoryId'], '77');
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {
            'note': {'id': 77, 'kind': 1, 'status': 1, 'privacy': 1},
            'messages': [],
            'messageCount': 0,
            'relatedMemories': [],
          },
        });
      },
      '/api/memory/insights': (_) => jsonResponse({
            'code': 200, 'message': 'ok', 'data': [],
          }),
      '/api/memory/ai/opening': (_) => jsonResponse({
            'code': 200, 'message': 'ok',
            'data': {'opening': '很高兴见到这一刻。'},
          }),
    }), const ShiguangHomePage()));
    await tester.pumpAndSettle();

    // 首页点照片入口
    await tester.tap(find.byIcon(Icons.add_a_photo_outlined));
    await tester.pumpAndSettle();

    expect(createCalled, isTrue);
    // 已在对话页：开场白 + 输入框
    expect(find.text('很高兴见到这一刻。'), findsOneWidget);
    expect(find.text('说点什么，或者只发一张照片…'), findsOneWidget);
  });

  testWidgets('文字入口：写一句 → 开启对话 → 首句自动发出', (tester) async {
    var startBody = <String, dynamic>{};
    var sendBody = <String, dynamic>{};
    var openingCalled = false;
    await tester.pumpWidget(host(memoryApiMock(overrides: {
      '/api/memory/chat/start': (request) {
        startBody = jsonDecode((request as http.Request).body) as Map<String, dynamic>;
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'id': 88, 'kind': 2, 'status': 1, 'privacy': 1, 'autoTitle': '很圆的月亮'},
        });
      },
      '/api/memory/detail': (_) => jsonResponse({
            'code': 200, 'message': 'ok',
            'data': {
              'note': {'id': 88, 'kind': 2, 'status': 1, 'privacy': 1, 'autoTitle': '很圆的月亮'},
              'messages': [],
              'messageCount': 0,
              'relatedMemories': [],
            },
          }),
      '/api/memory/insights': (_) => jsonResponse({
            'code': 200, 'message': 'ok', 'data': [],
          }),
      '/api/memory/ai/opening': (_) {
        openingCalled = true;
        return jsonResponse({'code': 200, 'message': 'ok', 'data': {'opening': ''}});
      },
      '/api/memory/chat/send': (request) {
        sendBody = jsonDecode((request as http.Request).body) as Map<String, dynamic>;
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {
            'reply': '月亮很圆，我看见了。',
            'emotion': '松弛',
            'status': 2,
            'recalled': false,
            'relatedMemories': [],
          },
        });
      },
    }), const ShiguangHomePage()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '今天下班路上看到很圆的月亮');
    await tester.pump(); // 让输入框重建，发送按钮解除禁用
    await tester.tap(find.byIcon(Icons.send_outlined));
    await tester.pumpAndSettle();

    // 标题由 AI 写：创建时不再传标题，只传第一句
    expect(startBody['content'], '今天下班路上看到很圆的月亮');
    expect(startBody.containsKey('title'), isFalse);
    // 第一句作为对话首条消息发出
    expect(sendBody['memoryId'], 88);
    expect(sendBody['content'], '今天下班路上看到很圆的月亮');
    // 已有首句，不再取开场白
    expect(openingCalled, isFalse);
    // 对话页：AI 标题 + 回复
    expect(find.text('很圆的月亮'), findsOneWidget);
    expect(find.text('月亮很圆，我看见了。'), findsOneWidget);
  });

  testWidgets('对话：直接发送 → 打字机显现回复', (tester) async {
    var sendBody = <String, dynamic>{};
    await tester.pumpWidget(host(MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/memory/detail') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {
            'note': {'id': 5, 'kind': 1, 'status': 2, 'privacy': 1},
            'messages': [],
            'messageCount': 0,
            'relatedMemories': [],
          },
        });
      }
      if (path == '/api/memory/insights') {
        return jsonResponse({'code': 200, 'message': 'ok', 'data': []});
      }
      if (path == '/api/memory/ai/opening') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'opening': '在呢。'},
        });
      }
      if (path == '/api/memory/chat/send') {
        sendBody = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {
            'reply': '嗯，先歇歇。',
            'emotion': '松弛',
            'status': 2,
            'recalled': false,
            'relatedMemories': [],
          },
        });
      }
      return jsonResponse({'code': 200, 'message': 'ok', 'data': null});
    }), MemoryDetailPage(memoryId: 5)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '今天有点累');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    // 请求直接发送，不再携带验证码
    expect(sendBody['memoryId'], 5);
    expect(sendBody.containsKey('captchaKey'), isFalse);
    expect(sendBody.containsKey('captchaCode'), isFalse);
    // 打字机结束后回复完整显现
    expect(find.text('嗯，先歇歇。'), findsOneWidget);
  });

  testWidgets('封存记忆：首次加载即带 X-Sealed-Token', (tester) async {
    String? sealedHeader;
    final store = TokenStore();
    await store.saveSealedToken('seal-abc');
    final api = ApiClient(
      store,
      client: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/memory/detail') {
          sealedHeader = request.headers['X-Sealed-Token'];
          return jsonResponse({
            'code': 200, 'message': 'ok',
            'data': {
              'note': {'id': 66, 'kind': 1, 'status': 2, 'privacy': 2},
              'messages': [],
              'messageCount': 0,
              'relatedMemories': [],
            },
          });
        }
        if (path == '/api/memory/insights') {
          return jsonResponse({'code': 200, 'message': 'ok', 'data': []});
        }
        return jsonResponse({'code': 200, 'message': 'ok', 'data': null});
      }),
    );
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<TokenStore>.value(value: store),
        ChangeNotifierProvider<AuthState>.value(value: AuthState(api, store)..bootstrap()),
        ChangeNotifierProvider<PinState>.value(value: PinState(api, store)),
      ],
      child: const MaterialApp(home: MemoryDetailPage(memoryId: 66)),
    ));
    await tester.pumpAndSettle();

    // 回归：详情未加载前无法判断 privacy，但必须先把解锁令牌带上，否则 403
    expect(sealedHeader, 'seal-abc');
    expect(find.text('（无标题）'), findsOneWidget);
  });
}
