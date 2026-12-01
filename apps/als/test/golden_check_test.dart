import 'dart:convert';

import 'package:als/app.dart';
import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/state/auth_state.dart';
import 'package:als/state/pin_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 自查渲染用的截图（flutter test --update-goldens 生成），非回归断言。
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

  Widget host(MockClient mock, {bool loggedIn = false}) {
    final store = TokenStore();
    final api = ApiClient(store, client: mock);
    final auth = AuthState(api, store)..bootstrap();
    if (loggedIn) {
      store.saveSession(const StoredSession(token: 't', role: 'READER', username: 'sjy'));
    }
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        Provider<TokenStore>.value(value: store),
        ChangeNotifierProvider<AuthState>.value(value: auth),
        ChangeNotifierProvider<PinState>.value(value: PinState(api, store)),
      ],
      child: const AlsApp(),
    );
  }

  MockClient fullMock() {
    return MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/memory/pin/status') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'hasPin': true, 'locked': false, 'lockedUntil': '', 'unlocked': true},
        });
      }
      if (path == '/api/memory/stat') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': {'continueDays': 3, 'totalMemory': 2, 'chattingCount': 1},
        });
      }
      if (path == '/api/memory/timeline') {
        return jsonResponse({
          'code': 200, 'message': 'ok',
          'data': [
            {
              'year': 2026, 'month': 10, 'count': 2,
              'memories': [
                {
                  'id': 1, 'autoTitle': '海边的一个下午',
                  'diaryPreview': '风很大，但我们聊得很慢，浪打上来的时候谁都没有说话。',
                  'status': 3, 'privacy': 1, 'kind': 2,
                  'emotions': '松弛,治愈', 'messageCount': 6,
                  'finishTime': '2026-10-12T18:30:00',
                },
                {
                  'id': 2, 'autoTitle': '三味火锅热气腾腾',
                  'diaryPreview': '特意点了那个锅底，番茄的红煮进汤里。',
                  'status': 2, 'privacy': 0, 'kind': 1,
                  'coverPhoto': '/api/memory/photo/5',
                  'emotions': '开心', 'messageCount': 2,
                  'finishTime': '2026-10-26T19:00:00',
                },
              ],
            },
          ],
        });
      }
      if (path == '/api/idea/board') {
        return jsonResponse({'code': 200, 'message': 'ok', 'data': []});
      }
      return jsonResponse({'code': 200, 'message': 'ok', 'data': null});
    });
  }

  testWidgets('golden: 登录页', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1080, 2160));
    await tester.pumpWidget(host(fullMock()));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/login.png'));
  });

  testWidgets('golden: 拾光首页（登录后）', (tester) async {
    // 预置当天万年历缓存：测试环境无外网，否则卡片只能渲染错误态
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'als.almanac.${now.year}-${now.month}-${now.day}': jsonEncode({
        'code': 200,
        'ynian': '2026',
        'yyue': '10',
        'yri': '12',
        'nyue': '九月',
        'nri': '廿二',
        'ganzhinian': '丙午年',
        'ganzhiyue': '戊戌月',
        'ganzhiri': '己卯日',
        'xingqi': '星期一',
        'yi': '祭祀|祈福|会友',
        'ji': '动土|开仓',
        'jieri': '',
        'shengxiao': '马',
        'xingzuo': '天秤座',
        'riwuxing': '城墙土',
        'xingxiu': '室宿',
        'liuyao': '赤口',
        'xiangchong': '冲鸡煞西',
        'jieqi': '寒露',
        'jieqimsg': '寒露 第5天（距下一个节气“霜降”，还有10天）',
      }),
    });
    await tester.binding.setSurfaceSize(const Size(1080, 2160));
    await tester.pumpWidget(host(fullMock(), loggedIn: true));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/home.png'));
  });
}
