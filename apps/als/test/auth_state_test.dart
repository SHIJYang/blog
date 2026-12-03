import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/network/api_exception.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/state/auth_state.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  AuthState buildAuth(MockClient mockClient) {
    final store = TokenStore();
    final api = ApiClient(store, client: mockClient);
    return AuthState(api, store);
  }

  test('bootstrap：无会话 → unauthenticated；有会话 → authenticated', () async {
    final auth = buildAuth(MockClient((_) async => jsonResponse('')));
    await auth.bootstrap();
    expect(auth.status, AuthStatus.unauthenticated);

    await TokenStore().saveSession(const StoredSession(token: 't1', role: 'ADMIN', username: 'sjy'));
    final auth2 = buildAuth(MockClient((_) async => jsonResponse('')));
    await auth2.bootstrap();
    expect(auth2.status, AuthStatus.authenticated);
    expect(auth2.username, 'sjy');
  });

  test('login 成功后持久化会话并置 authenticated', () async {
    final auth = buildAuth(MockClient((request) async {
      expect(request.url.path, '/api/auth/login');
      expect(jsonDecode(request.body)['username'], 'sjy');
      return jsonResponse({
        'code': 200,
        'message': '操作成功',
        'data': {'token': 'jwt-9', 'role': 'AUTHOR'},
      });
    }));
    await auth.bootstrap();
    await auth.login('sjy', 'secret');
    expect(auth.status, AuthStatus.authenticated);
    expect(auth.token, 'jwt-9');
    expect(auth.role, 'AUTHOR');

    // 持久化生效：新实例能恢复
    final restored = buildAuth(MockClient((_) async => jsonResponse('')));
    await restored.bootstrap();
    expect(restored.token, 'jwt-9');
  });

  test('logout 清空会话并回 unauthenticated', () async {
    final auth = buildAuth(MockClient((_) async => jsonResponse({
          'code': 200,
          'message': 'ok',
          'data': {'token': 't2', 'role': 'READER'},
        })));
    await auth.bootstrap();
    await auth.login('a', 'b');
    expect(auth.isAuthenticated, isTrue);

    auth.logout();
    expect(auth.status, AuthStatus.unauthenticated);
    expect(auth.token, isNull);
    // 本地也清了
    expect(await TokenStore().readSession(), isNull);
  });

  test('启动时 token 已失效（/me 返回 403 空 body）→ 直接回未登录', () async {
    final store = TokenStore();
    await store.saveSession(const StoredSession(token: 'expired', role: 'READER', username: 'x'));
    await store.saveSealedToken('seal-old');

    // 2026-12 起 bootstrap 会主动拉一次 /api/auth/me：
    // token 过期时不再先进入主界面再被 403 踢出，而是启动即回登录页。
    final auth = buildAuth(MockClient((_) async => http.Response('', 403)));
    await auth.bootstrap();

    expect(auth.isAuthenticated, isFalse);
    expect(auth.status, AuthStatus.unauthenticated);
    // 本地凭证（含封存令牌）也被清掉
    expect(await store.readSession(), isNull);
    expect(await store.readSealedToken(), isNull);
  });

  test('运行中请求被判掉线（HTTP 403 空 body）时自动登出', () async {
    final store = TokenStore();
    await store.saveSession(const StoredSession(token: 'ok', role: 'READER', username: 'x'));
    await store.saveSealedToken('seal-old');

    // 先让启动时的续期 + /me 正常返回（模拟"登录态健康"），再让后续请求 403
    final api = ApiClient(
      store,
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/refresh') {
          return jsonResponse({
            'code': 200,
            'message': '续期成功',
            'data': {'token': 'ok2', 'role': 'READER'},
          });
        }
        if (request.url.path == '/api/auth/me') {
          return jsonResponse({
            'code': 200,
            'message': '操作成功',
            'data': {
              'id': 7,
              'username': 'x',
              'nickname': '小徐',
              'email': 'x@example.com',
              'role': 'READER',
            },
          });
        }
        return http.Response('', 403); // token 过期：Security 层拒绝
      }),
    );
    final auth = AuthState(api, store);
    await auth.bootstrap();
    expect(auth.isAuthenticated, isTrue);
    expect(auth.displayName, '小徐');

    // 403 空 body → ApiClient.onUnauthorized → AuthState.logout
    await expectLater(api.get('/api/memory/list'), throwsA(isA<ApiException>()));
    expect(auth.status, AuthStatus.unauthenticated);
    expect(await store.readSession(), isNull);
    expect(await store.readSealedToken(), isNull);
  });
}
