import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/local_cache.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/data/services/public_service.dart';
import 'package:als/state/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> okData(Object? data) =>
    {'code': 200, 'message': 'ok', 'data': data};

/// 本地缓存回归：TTL / 命中与绕过 / 封存不落盘 / 用户资料离线恢复 / 登出清理。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('LocalCache：写入/读取、TTL 过期、按前缀清理', () async {
    await LocalCache.write('a.key', {'x': 1});
    expect(await LocalCache.read('a.key'), {'x': 1});
    expect(await LocalCache.read('a.key', ttl: const Duration(minutes: 1)), {'x': 1});

    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(await LocalCache.read('a.key', ttl: const Duration(milliseconds: 1)), isNull);
    expect(await LocalCache.read('a.key'), {'x': 1}); // ttl=null 永不过期

    await LocalCache.write('u.sjy.phase', {'p': 1});
    await LocalCache.clearPrefix('u.sjy.');
    expect(await LocalCache.read('u.sjy.phase'), isNull);
    expect(await LocalCache.read('a.key'), {'x': 1});
  });

  test('ApiClient.get：cacheTtl 命中缓存（参数顺序无关）、bypassCache 强制请求、sealed 不落盘', () async {
    final store = TokenStore();
    await store.saveSession(const StoredSession(token: 'jwt', role: 'READER', username: 'sjy'));
    await store.saveSealedToken('seal-1');

    var calls = 0;
    final client = ApiClient(
      store,
      client: MockClient((request) async {
        calls += 1;
        return jsonResponse(okData({'calls': calls}));
      }),
    );

    final first = await client.get(
      '/api/memory/phase',
      query: {'days': '30', 'x': '1'},
      cacheTtl: const Duration(hours: 1),
    );
    expect((first as Map)['calls'], 1);
    final second = await client.get(
      '/api/memory/phase',
      query: {'x': '1', 'days': '30'},
      cacheTtl: const Duration(hours: 1),
    );
    expect((second as Map)['calls'], 1);
    expect(calls, 1);

    final forced = await client.get(
      '/api/memory/phase',
      query: {'days': '30', 'x': '1'},
      cacheTtl: const Duration(hours: 1),
      bypassCache: true,
    );
    expect((forced as Map)['calls'], 2);
    expect(calls, 2);

    await client.get(
      '/api/memory/phase',
      query: {'days': '7'},
      cacheTtl: const Duration(hours: 1),
    );
    expect(calls, 3);

    // 封存请求不读写本地缓存
    await client.get(
      '/api/memory/ai/opening',
      query: {'memoryId': '1'},
      sealed: true,
      cacheTtl: const Duration(days: 7),
    );
    await client.get(
      '/api/memory/ai/opening',
      query: {'memoryId': '1'},
      sealed: true,
      cacheTtl: const Duration(days: 7),
    );
    expect(calls, 5);
  });

  test('资料本地缓存：断网启动仍显示上次昵称；登出清空用户态缓存', () async {
    final store = TokenStore();
    var online = true;
    MockClient client() => MockClient((request) async {
          if (!online) throw http.ClientException('offline');
          final path = request.url.path;
          if (path == '/api/auth/login') {
            return jsonResponse(okData({'token': 'jwt-1', 'role': 'READER'}));
          }
          if (path == '/api/auth/me') {
            return jsonResponse(okData({
              'id': 9,
              'username': 'sjy',
              'nickname': '小施',
              'email': 'sjy@example.com',
              'role': 'READER',
            }));
          }
          return jsonResponse(okData(null));
        });

    final api1 = ApiClient(store, client: client());
    final auth1 = AuthState(api1, store);
    await auth1.bootstrap();
    expect(auth1.status, AuthStatus.unauthenticated);

    await auth1.login('sjy', 'secret');
    expect(auth1.displayName, '小施');
    await api1.get(
      '/api/memory/phase',
      query: {'days': '30'},
      cacheTtl: const Duration(hours: 1),
    );
    expect(await LocalCache.read('u.sjy.profile'), isNotNull);

    // 模拟重启且断网：新实例仍能恢复会话并从本地缓存拿到资料
    online = false;
    final store2 = TokenStore();
    final auth2 = AuthState(ApiClient(store2, client: client()), store2);
    await auth2.bootstrap();
    expect(auth2.isAuthenticated, isTrue);
    expect(auth2.displayName, '小施');

    // 登出：凭证与 u.sjy.* 缓存一并清掉，公开缓存不受影响
    await LocalCache.write('a.public', {'ok': true});
    auth2.logout();
    expect(auth2.isAuthenticated, isFalse);
    expect(await LocalCache.read('u.sjy.profile'), isNull);
    expect(await LocalCache.read('u.sjy./api/memory/phase?days=30'), isNull);
    expect(await LocalCache.read('a.public'), {'ok': true});
    expect(await TokenStore().readSession(), isNull);
  });

  test('公开文章列表：首页命中本地缓存，refresh 强制拉取并覆盖缓存', () async {
    final store = TokenStore();
    var calls = 0;
    final api = ApiClient(
      store,
      client: MockClient((request) async {
        calls += 1;
        return jsonResponse(okData({
          'records': [
            {'id': calls, 'title': '文章$calls'},
          ],
          'total': 1,
          'size': 20,
          'current': 1,
        }));
      }),
    );
    final service = PublicArticleService(api);

    final first = await service.page(current: 1, size: 20);
    expect(first.records.single.id, 1);
    final second = await service.page(current: 1, size: 20);
    expect(second.records.single.id, 1);
    expect(calls, 1);

    final refreshed = await service.page(current: 1, size: 20, refresh: true);
    expect(refreshed.records.single.id, 2);
    expect(calls, 2);

    // 刷新后的结果已覆盖缓存
    final again = await service.page(current: 1, size: 20);
    expect(again.records.single.id, 2);
    expect(calls, 2);
  });
}
