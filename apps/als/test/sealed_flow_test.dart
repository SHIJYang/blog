import 'dart:convert';
import 'dart:typed_data';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/data/services/memory_service.dart';
import 'package:als/presentation/shiguang/memory_detail_page.dart';
import 'package:als/presentation/shiguang/shiguang_home_page.dart';
import 'package:als/state/auth_state.dart';
import 'package:als/state/pin_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> okData(Object? data) =>
    {'code': 200, 'message': 'ok', 'data': data};

/// 封存记忆流程回归：受控接口必须带 X-Sealed-Token、封存后不硬刷详情、
/// 登录态切换时 PIN 状态同步、首页 PIN 查询失败不拖垮整页。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('封存记忆的写/搜接口带 X-Sealed-Token；未封存请求不带', () async {
    final store = TokenStore();
    await store.saveSession(const StoredSession(token: 'jwt', role: 'READER', username: 'sjy'));
    await store.saveSealedToken('seal-1');

    final calls = <String, List<String?>>{};
    final client = ApiClient(
      store,
      client: MockClient((request) async {
        final header = request.headers['X-Sealed-Token'];
        calls.putIfAbsent(request.url.path, () => []).add(header);
        if (request.url.path == '/api/memory/chat/img') {
          return jsonResponse(okData({'id': 1, 'msgType': 3, 'imgUrl': '/api/memory/photo/1'}));
        }
        if (request.url.path == '/api/memory/search') {
          return jsonResponse(okData({
            'records': <Object>[],
            'total': 0,
            'size': 10,
            'current': 1,
            'pages': 1,
          }));
        }
        if (request.url.path == '/api/memory/on-this-day') {
          return jsonResponse(okData(<Object>[]));
        }
        return jsonResponse(okData({'id': 1, 'status': 3, 'privacy': 2, 'kind': 2}));
      }),
    );
    final service = MemoryService(client);

    await service.update(memoryId: 1, autoTitle: '标题', sealed: true);
    await service.setPrivacy(1, 1, sealed: true);
    await service.publish(1, sealed: true);
    await service.chatImage(1, Uint8List.fromList([1, 2, 3]), 'a.jpg', sealed: true);
    await service.search('关键词', sealed: true);
    await service.onThisDay(sealed: true);
    // 对照：未解锁时（sealed=false）不带该头
    await service.update(memoryId: 1, autoTitle: '标题');
    await service.search('关键词');

    expect(calls['/api/memory/update'], ['seal-1', null]);
    expect(calls['/api/memory/privacy'], ['seal-1']);
    expect(calls['/api/memory/publish'], ['seal-1']);
    expect(calls['/api/memory/chat/img'], ['seal-1']);
    expect(calls['/api/memory/search'], ['seal-1', null]);
    expect(calls['/api/memory/on-this-day'], ['seal-1']);
  });

  testWidgets('封存记忆详情：编辑保存带 X-Sealed-Token', (tester) async {
    final store = TokenStore();
    await store.saveSession(const StoredSession(token: 'jwt', role: 'READER', username: 'sjy'));
    await store.saveSealedToken('seal-9');

    var updateSealedHeader = '';
    final mock = MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/memory/detail') {
        return jsonResponse(okData({
          'note': {
            'id': 9,
            'kind': 1,
            'status': 3,
            'privacy': 2,
            'autoTitle': '旧标题',
            'finalDiary': '旧日记',
          },
          'messages': <Object>[],
          'messageCount': 0,
          'relatedMemories': <Object>[],
        }));
      }
      if (path == '/api/memory/insights') return jsonResponse(okData(<Object>[]));
      if (path == '/api/memory/ai/opening') return jsonResponse(okData({'opening': ''}));
      if (path == '/api/memory/update') {
        updateSealedHeader = request.headers['X-Sealed-Token'] ?? '';
        return jsonResponse(okData({'id': 9, 'kind': 1, 'status': 3, 'privacy': 2}));
      }
      return jsonResponse(okData(null));
    });
    final api = ApiClient(store, client: mock);
    final pin = PinState(api, store)..sealedToken = 'seal-9';

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<TokenStore>.value(value: store),
        ChangeNotifierProvider<AuthState>.value(value: AuthState(api, store)),
        ChangeNotifierProvider<PinState>.value(value: pin),
      ],
      child: const MaterialApp(home: MemoryDetailPage(memoryId: 9)),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('编辑'));
    await tester.pumpAndSettle();
    expect(find.text('编辑记忆'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, '保存'));
    await tester.pumpAndSettle();

    expect(updateSealedHeader, 'seal-9');
  });

  testWidgets('私密记忆设为封存：刷新 PIN 状态、成功后返回上一页（不硬刷详情）', (tester) async {
    final store = TokenStore();
    await store.saveSession(const StoredSession(token: 'jwt', role: 'READER', username: 'sjy'));

    var pinStatusCalled = 0;
    var privacyBody = '';
    var detailCalled = 0;
    final mock = MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/memory/pin/status') {
        pinStatusCalled += 1;
        return jsonResponse(okData({
          'hasPin': true,
          'locked': false,
          'lockedUntil': '',
          'unlocked': false,
        }));
      }
      if (path == '/api/memory/detail') {
        detailCalled += 1;
        return jsonResponse(okData({
          'note': {'id': 5, 'kind': 2, 'status': 3, 'privacy': 1, 'autoTitle': '私密记忆'},
          'messages': <Object>[],
          'messageCount': 0,
          'relatedMemories': <Object>[],
        }));
      }
      if (path == '/api/memory/insights') return jsonResponse(okData(<Object>[]));
      if (path == '/api/memory/ai/opening') return jsonResponse(okData({'opening': ''}));
      if (path == '/api/memory/privacy') {
        privacyBody = request.body;
        return jsonResponse(okData({'id': 5, 'kind': 2, 'status': 3, 'privacy': 2}));
      }
      return jsonResponse(okData(null));
    });
    final api = ApiClient(store, client: mock);

    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<TokenStore>.value(value: store),
        ChangeNotifierProvider<AuthState>.value(value: AuthState(api, store)),
        ChangeNotifierProvider<PinState>.value(value: PinState(api, store)),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MemoryDetailPage(memoryId: 5)),
              ),
              child: const Text('打开记忆'),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('打开记忆'));
    await tester.pumpAndSettle();
    expect(detailCalled, 1);

    await tester.tap(find.byTooltip('隐私'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('封存 · 需要 PIN 解锁'));
    await tester.pumpAndSettle();

    expect(pinStatusCalled, greaterThanOrEqualTo(1));
    expect(jsonDecode(privacyBody)['privacy'], 2);
    // 未解锁时封存后详情不再重拉，直接回到上一页
    expect(detailCalled, 1);
    expect(find.text('打开记忆'), findsOneWidget);
    expect(find.byType(MemoryDetailPage), findsNothing);
  });

  test('首页：PIN 状态查询失败时仍加载统计与时光轴', () async {
    final store = TokenStore();
    final api = ApiClient(
      store,
      client: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/memory/pin/status') {
          return jsonResponse({'code': 500, 'message': '服务繁忙', 'data': null});
        }
        if (path == '/api/memory/stat') {
          return jsonResponse(okData({'continueDays': 2, 'totalMemory': 3, 'chattingCount': 1}));
        }
        if (path == '/api/memory/timeline') return jsonResponse(okData(<Object>[]));
        if (path == '/api/memory/phase') return jsonResponse(okData(<String, Object>{}));
        return jsonResponse(okData(null));
      }),
    );

    final state = ShiguangState(api);
    await state.refreshAll();

    expect(state.error, isNull);
    expect(state.stat, isNotNull);
    expect(state.groups, isEmpty);
    state.dispose();
  });

  test('PinState.clearLocal 清空内存态并通知监听者', () async {
    final store = TokenStore();
    await store.saveSealedToken('seal-x');
    final pin = PinState(ApiClient(store), store)
      ..sealedToken = 'seal-x'
      ..status = null;
    var notified = 0;
    pin.addListener(() => notified += 1);

    pin.clearLocal();

    expect(pin.sealedToken, isNull);
    expect(pin.status, isNull);
    expect(notified, 1);
    expect(await store.readSealedToken(), isNull);
  });
}
