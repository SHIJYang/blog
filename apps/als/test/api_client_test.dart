import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/network/api_exception.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 统一 UTF-8 JSON 响应（默认 latin1 会因中文报错）。
http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// ApiClient 核心行为：Result 解包 / 401 掉线 / 403 提示 / sealed 头 / 图片 URL。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<TokenStore> storeWithSession() async {
    final store = TokenStore();
    await store.saveSession(const StoredSession(token: 'jwt-token', role: 'READER', username: 'sjy'));
    return store;
  }

  test('成功响应直接解出 data', () async {
    final store = await storeWithSession();
    var calledUnauthorized = false;
    final client = ApiClient(
      store,
      onUnauthorized: () => calledUnauthorized = true,
      client: MockClient((request) async {
        expect(request.url.path, '/api/memory/stat');
        expect(request.headers['Authorization'], 'Bearer jwt-token');
        return jsonResponse({
          'code': 200,
          'message': '操作成功',
          'data': {'continueDays': 3, 'totalMemory': 14},
        });
      }),
    );
    final data = await client.get('/api/memory/stat') as Map<String, dynamic>;
    expect(data['continueDays'], 3);
    expect(calledUnauthorized, isFalse);
  });

  test('业务错误抛 ApiException 且不清登录态', () async {
    final store = await storeWithSession();
    var calledUnauthorized = false;
    final client = ApiClient(
      store,
      onUnauthorized: () => calledUnauthorized = true,
      client: MockClient((_) async => jsonResponse({'code': 409, 'message': '非法的状态迁移'})),
    );
    await expectLater(
      client.get('/api/idea/1'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 409).having((e) => e.message, 'message', '非法的状态迁移')),
    );
    expect(calledUnauthorized, isFalse);
    // 登录态仍在
    expect((await store.readSession())?.token, 'jwt-token');
  });

  test('body code=401 触发 onUnauthorized 并抛 401', () async {
    final store = await storeWithSession();
    var calledUnauthorized = false;
    final client = ApiClient(
      store,
      onUnauthorized: () => calledUnauthorized = true,
      client: MockClient((_) async => jsonResponse({'code': 401, 'message': '用户名或密码错误'})),
    );
    await expectLater(
      client.post('/api/auth/login', body: {}),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 401)),
    );
    expect(calledUnauthorized, isTrue);
  });

  test('HTTP 403 空 body（Security 未登录拒绝）视为掉线', () async {
    final store = await storeWithSession();
    var calledUnauthorized = false;
    final client = ApiClient(
      store,
      onUnauthorized: () => calledUnauthorized = true,
      client: MockClient((_) async => http.Response('', 403)),
    );
    await expectLater(
      client.get('/api/memory/list'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 401)),
    );
    expect(calledUnauthorized, isTrue);
  });

  test('sealed: true 带 X-Sealed-Token 头', () async {
    final store = await storeWithSession();
    await store.saveSealedToken('seal-abc');
    String? sealedHeader;
    final client = ApiClient(
      store,
      client: MockClient((request) async {
        sealedHeader = request.headers['X-Sealed-Token'];
        return jsonResponse({'code': 200, 'message': 'ok', 'data': null});
      }),
    );
    await client.get('/api/memory/pin/status', sealed: true);
    expect(sealedHeader, 'seal-abc');
  });

  test('resolveImageUrl：受控路径拼 token，公网 URL 原样，封存拼 sealedToken', () {
    expect(
      ApiClient.resolveImageUrl('/api/memory/photo/1', token: 'jwt-x'),
      contains('/api/memory/photo/1?token=jwt-x'),
    );
    expect(
      ApiClient.resolveImageUrl('https://picui.cn/a.png', token: 'jwt-x'),
      'https://picui.cn/a.png',
    );
    final sealed = ApiClient.resolveImageUrl('/api/memory/photo/2', token: 'jwt-x', sealedToken: 'seal-9');
    expect(sealed, contains('token=jwt-x'));
    expect(sealed, contains('sealedToken=seal-9'));
  });

  test('连不上后端抛网络异常（code=-1）', () async {
    final store = await storeWithSession();
    final client = ApiClient(
      store,
      client: MockClient((_) async => throw http.ClientException('refused')),
    );
    await expectLater(
      client.get('/api/memory/stat'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', ApiException.networkError)),
    );
  });
}
