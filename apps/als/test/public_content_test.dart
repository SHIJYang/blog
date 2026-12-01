import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/core/theme/app_theme.dart';
import 'package:als/core/utils/article_markdown.dart';
import 'package:als/data/models/public_models.dart';
import 'package:als/presentation/shiguang/public_article_detail_page.dart';
import 'package:als/presentation/shiguang/public_articles_page.dart';
import 'package:als/presentation/shiguang/public_memory_detail_page.dart';
import 'package:als/presentation/shiguang/widgets/html_content.dart';
import 'package:als/state/auth_state.dart';
import 'package:als/state/pin_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response jsonResponse(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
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

  testWidgets('公开记忆详情：免登录加载正文', (tester) async {
    await tester.pumpWidget(
      host(
        MockClient((request) async {
          expect(request.url.path, '/api/public/memories/1');
          expect(request.headers['Authorization'], isNull);
          return jsonResponse({
            'code': 200,
            'message': 'ok',
            'data': {
              'id': 1,
              'title': '海边的一个下午',
              'diary': '风很大，但我们聊得很慢。',
              'authorNickname': 'sps',
              'emotions': '松弛',
              'finishTime': '2026-10-01T18:30:00',
            },
          });
        }),
        const PublicMemoryDetailPage(memoryId: 1),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('海边的一个下午'), findsOneWidget);
    expect(find.text('sps'), findsOneWidget);
  });

  testWidgets('公开文章列表：加载完成渲染文章卡', (tester) async {
    await tester.pumpWidget(
      host(
        MockClient((request) async {
          expect(request.url.path, '/api/public/articles/page');
          return jsonResponse({
            'code': 200,
            'message': 'ok',
            'data': {
              'records': [
                {
                  'id': 17,
                  'title': '海边的下午',
                  'summary': '风很大，但我们聊得很慢。',
                  'authorName': '施景阳',
                  'views': 12,
                  'createTime': '2026-10-01T18:30:00',
                  'categories': [
                    {'id': 2, 'name': '拾光记忆'},
                  ],
                },
              ],
              'total': 1,
              'size': 20,
              'current': 1,
              'pages': 1,
            },
          });
        }),
        const PublicArticlesPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('海边的下午'), findsOneWidget);
    expect(find.text('施景阳'), findsOneWidget);
    expect(find.text('拾光记忆'), findsOneWidget);
  });

  testWidgets('公开文章详情：HTML 正文渲染', (tester) async {
    await tester.pumpWidget(
      host(
        MockClient((request) async {
          expect(request.url.path, '/api/public/articles/17');
          return jsonResponse({
            'code': 200,
            'message': 'ok',
            'data': {
              'id': 17,
              'authorName': '施景阳',
              'title': '海边的下午',
              'content': '<p>风很大，但我们聊得很慢。</p><h2>后来</h2><p>天黑了才回去。</p>',
              'summary': '一句话摘要',
              'views': 12,
              'sourceMemoryId': 28,
              'createTime': '2026-10-01T18:30:00',
            },
          });
        }),
        const PublicArticleDetailPage(articleId: 17),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('海边的下午'), findsOneWidget);
    expect(find.byType(HtmlContent), findsOneWidget);
    expect(find.text('12 次阅读'), findsOneWidget);
    expect(find.text('来自拾光记忆 · 公开文章'), findsOneWidget);
  });

  test('PublicArticle 空字段兜底', () {
    final article = PublicArticle.fromJson({'id': 1});
    expect(article.title, isNull);
    expect(article.views, 0);
    expect(article.categories, isEmpty);
    expect(article.tags, isEmpty);
  });

  testWidgets('HtmlContent：标题 / 代码块 / 任务列表 / 表格 / 引用可渲染', (tester) async {
    const markdown = '''
# 标题

```dart
void main() {}
```

- [x] 已完成
- 未完成

| 项目 | 状态 |
| --- | --- |
| 首页 | 完成 |

> 引用一句
''';
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: HtmlContent(html: articleContentToHtml(markdown)),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.textContaining('标题', findRichText: true), findsWidgets);
    expect(find.text('DART'), findsOneWidget);
    expect(find.byIcon(Icons.check_box), findsOneWidget);
    expect(find.text('·'), findsWidgets);
    expect(find.byType(Table), findsOneWidget);
    expect(find.textContaining('引用一句', findRichText: true), findsWidgets);
  });
}
