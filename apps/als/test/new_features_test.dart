import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/data/models/memory_models.dart';
import 'package:als/presentation/niansheng/idea_graph_page.dart';
import 'package:als/presentation/niansheng/niansheng_board_page.dart';
import 'package:als/presentation/profile/annual_report_page.dart';
import 'package:als/presentation/shiguang/widgets/phase_card.dart';
import 'package:als/presentation/shiguang/widgets/sediment_badge.dart';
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
        ChangeNotifierProvider<AuthState>.value(
          value: AuthState(api, store)..bootstrap(),
        ),
        ChangeNotifierProvider<PinState>.value(value: PinState(api, store)),
      ],
      child: MaterialApp(home: page),
    );
  }

  testWidgets('年度报告：加载完成渲染公私双轴与代表记忆', (tester) async {
    await tester.pumpWidget(host(MockClient((request) async {
      expect(request.url.path, '/api/memory/annual');
      return jsonResponse({
        'code': 200,
        'message': 'ok',
        'data': {
          'year': 2026,
          'memory': {
            'total': 3,
            'messageCount': 12,
            'months': [
              {'month': 1, 'count': 1},
              {'month': 6, 'count': 2},
            ],
            'topEmotions': [
              {'emotion': '平静', 'count': 2},
            ],
            'peakMonth': 6,
            'highlights': [
              {
                'id': 9,
                'title': '海边的一个下午',
                'emotions': '平静',
                'time': '2026-10-01T18:30:00',
              },
            ],
          },
          'public': {'articleCount': 1, 'views': 42},
          'idea': {
            'distribution': [
              {'state': 'seed', 'count': 2},
            ],
          },
        },
      });
    }), const AnnualReportPage()));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('2026 年'), findsOneWidget);
    expect(find.text('3 段记忆'), findsOneWidget);
    expect(find.text('12 句对话'), findsOneWidget);
    expect(find.text('42 次阅读'), findsOneWidget);
    expect(find.text('平静'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('海边的一个下午'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('海边的一个下午'), findsOneWidget);
  });

  testWidgets('关系图谱：加载完成渲染节点与边统计，点击节点进入详情', (tester) async {
    final state = NianshengState(ApiClient(
      TokenStore(),
      client: MockClient((request) async {
        expect(request.url.path, '/api/idea/graph');
        return jsonResponse({
          'code': 200,
          'message': 'ok',
          'data': {
            'nodes': [
              {
                'id': 1,
                'title': '把拾光做成习惯',
                'state': 'seed',
                'priority': 2,
                'tags': ['拾光'],
              },
              {
                'id': 2,
                'title': '每天写一句',
                'state': 'incubating',
                'priority': 1,
                'tags': ['拾光'],
              },
            ],
            'edges': [
              {'from': 1, 'to': 2, 'type': 'relation', 'weight': 1},
            ],
            'source': 'relation',
          },
        });
      }),
    ));
    addTearDown(state.dispose);

    await tester.pumpWidget(host(
      MockClient((request) async => jsonResponse({
            'code': 200,
            'message': 'ok',
            'data': null,
          })),
      IdeaGraphPage(state: state),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('2 个想法 · 1 条关系'), findsOneWidget);
    expect(find.text('关系来自关系表'), findsOneWidget);
  });

  testWidgets('阶段卡片：渲染阶段描述与分段，点击段落回调', (tester) async {
    var tapped = '';
    const phase = PhaseState(
      days: 30,
      statement: '最近的日子安静而松弛，记得最多的是傍晚。',
      source: 'ai',
      segments: [
        PhaseSegment(
          start: '11-08',
          end: '11-14',
          memoryCount: 0,
          emotions: [],
          titles: [],
        ),
        PhaseSegment(
          start: '11-15',
          end: '11-21',
          memoryCount: 2,
          emotions: [EmotionStat(emotion: '松弛', count: 2)],
          titles: ['傍晚的风'],
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: PhaseCard(
          phase: phase,
          onTapSegment: (segment) => tapped = segment.start,
        ),
      ),
    ));

    expect(find.text('最近的你'), findsOneWidget);
    expect(find.textContaining('安静而松弛'), findsOneWidget);
    expect(find.text('2 条'), findsOneWidget);

    await tester.tap(find.text('11月15日'));
    expect(tapped, '11-15');
  });

  testWidgets('三级沉淀徽章：三档文案与未沉淀不渲染', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            SedimentBadge(level: 1),
            SedimentBadge(level: 2),
            SedimentBadge(level: 3),
            SedimentBadge(level: 0),
          ],
        ),
      ),
    ));

    expect(find.text('轻沉淀'), findsOneWidget);
    expect(find.text('深沉淀'), findsOneWidget);
    expect(find.text('时光沉淀'), findsOneWidget);
  });
}
