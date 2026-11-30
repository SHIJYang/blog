import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/presentation/shiguang/memory_detail_page.dart';
import 'package:als/presentation/shiguang/shiguang_home_page.dart';
import 'package:als/state/auth_state.dart';
import 'package:als/state/pin_state.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/material.dart';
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
/// 2. 对话发送 → 验证码前置弹窗 → 携码发送 → 打字机显现回复 → 记免验证窗口。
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
      if (path == '/api/memory/captcha') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'key': 'k1', 'image': 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='},
        });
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

  testWidgets('对话：验证码前置弹窗 → 携码发送 → 打字机显现回复', (tester) async {
    final store = TokenStore();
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
      if (path == '/api/memory/captcha') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'key': 'k1', 'image': 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='},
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

    // 无免验证窗口：直接发送 → 先弹验证码
    await tester.enterText(find.byType(TextField).first, '今天有点累');
    await tester.tap(find.byIcon(Icons.send_outlined));
    await tester.pumpAndSettle();
    expect(find.text('输入验证码'), findsOneWidget);

    // 输入验证码并确认
    await tester.enterText(find.widgetWithText(TextField, '不区分大小写'), 'ABCD');
    await tester.tap(find.widgetWithText(ElevatedButton, '确定'));
    await tester.pumpAndSettle();

    // 请求携带验证码
    expect(sendBody['memoryId'], 5);
    expect(sendBody['captchaKey'], 'k1');
    expect(sendBody['captchaCode'], 'ABCD');
    // 打字机结束后回复完整显现
    expect(find.text('嗯，先歇歇。'), findsOneWidget);
    // 免验证窗口已记下
    expect(await store.isCaptchaFree(), isTrue);
  });

  testWidgets('免验证窗口内：直接发送不弹验证码', (tester) async {
    final store = TokenStore();
    await store.markCaptchaFree();
    var captchaCalled = false;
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
      if (path == '/api/memory/captcha') {
        captchaCalled = true;
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'key': 'k1', 'image': 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='},
        });
      }
      if (path == '/api/memory/chat/send') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'reply': '好。', 'status': 2, 'relatedMemories': []},
        });
      }
      return jsonResponse({'code': 200, 'message': 'ok', 'data': null});
    }), MemoryDetailPage(memoryId: 5)));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '在吗');
    await tester.tap(find.byIcon(Icons.send_outlined));
    await tester.pumpAndSettle();

    expect(captchaCalled, isFalse);
    expect(find.text('好。'), findsOneWidget);
  });
}
