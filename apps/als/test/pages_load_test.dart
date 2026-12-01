import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/presentation/shiguang/emotions_page.dart';
import 'package:als/presentation/shiguang/on_this_day_page.dart';
import 'package:als/presentation/shiguang/public_memories_page.dart';
import 'package:als/state/auth_state.dart';
import 'package:als/state/pin_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 回归：详情类页面加载数据后必须离开加载态并渲染内容。
/// （历史 bug：成功路径漏 setState，数据到位但界面永远停在转圈。）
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

  final stillLoading = find.byType(CircularProgressIndicator);

  testWidgets('公开广场：加载完成渲染卡片列表', (tester) async {
    await tester.pumpWidget(host(MockClient((request) async {
      expect(request.url.path, '/api/public/memories/page');
      return jsonResponse({
        'code': 200,
        'message': 'ok',
        'data': {
          'records': [
            {
              'id': 1,
              'title': '海边的一个下午',
              'diary': '风很大，但我们聊得很慢。',
              'authorNickname': 'sps',
              'emotions': '松弛',
              'finishTime': '2026-10-01T18:30:00',
            },
            {
              'id': 2,
              'title': '三味火锅热气腾腾',
              'diary': '特意点了那个锅底。',
              'authorNickname': 'sps',
              'emotions': '开心',
            },
          ],
          'total': 2,
          'size': 20,
          'current': 1,
          'pages': 1,
        },
      });
    }, ), const PublicMemoriesPage()));
    await tester.pumpAndSettle();

    expect(stillLoading, findsNothing);
    expect(find.text('海边的一个下午'), findsOneWidget);
    expect(find.text('三味火锅热气腾腾'), findsOneWidget);
    expect(find.text('sps'), findsNWidgets(2));
  });

  testWidgets('那年今日：加载完成渲染记忆卡', (tester) async {
    await tester.pumpWidget(host(MockClient((request) async {
      expect(request.url.path, '/api/memory/on-this-day');
      return jsonResponse({
        'code': 200,
        'message': 'ok',
        'data': [
          {
            'id': 9,
            'autoTitle': '旧巷',
            'diaryPreview': '那天也是雨天…',
            'status': 3,
            'privacy': 1,
            'kind': 2,
            'messageCount': 0,
            'finishTime': '2025-10-26T18:00:00',
          },
        ],
      });
    }, ), const OnThisDayPage()));
    await tester.pumpAndSettle();

    expect(stillLoading, findsNothing);
    expect(find.text('旧巷'), findsOneWidget);
    expect(find.text('碎念'), findsOneWidget);
  });

  testWidgets('情绪统计：加载完成渲染分布条', (tester) async {
    await tester.pumpWidget(host(MockClient((request) async {
      expect(request.url.path, '/api/memory/emotion/stats');
      return jsonResponse({
        'code': 200,
        'message': 'ok',
        'data': [
          {'emotion': '开心', 'count': 12},
          {'emotion': '松弛', 'count': 7},
        ],
      });
    }, ), const EmotionsPage()));
    await tester.pumpAndSettle();

    expect(stillLoading, findsNothing);
    expect(find.text('开心'), findsOneWidget);
    expect(find.text('松弛'), findsOneWidget);
    expect(find.textContaining('12 次'), findsOneWidget);
  });
}
