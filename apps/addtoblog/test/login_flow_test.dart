import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:addtoblog/app.dart';
import 'package:addtoblog/app_dependencies.dart';
import 'package:addtoblog/data/local/auth_local_store.dart';
import 'package:addtoblog/data/models/api_result.dart';
import 'package:addtoblog/data/repositories/article_repository.dart';
import 'package:addtoblog/data/repositories/auth_repository.dart';
import 'package:addtoblog/data/repositories/image_repository.dart';
import 'package:addtoblog/data/services/api_client.dart';
import 'package:addtoblog/data/services/article_api_service.dart';
import 'package:addtoblog/data/services/auth_api_service.dart';
import 'package:addtoblog/data/services/image_api_service.dart';
import 'package:addtoblog/domain/entities/article.dart';
import 'package:addtoblog/presentation/panels/editor_panel.dart';
import 'package:addtoblog/presentation/panels/login_panel.dart';

/// 假客户端：按真实后端约定返回登录结果（HTTP 200 + body 里的业务码）。
class _FakeLoginClient extends ApiClient {
  _FakeLoginClient({this.code = 200, this.message = '操作成功', this.data})
    : super(baseUrl: 'https://example.test');

  final int code;
  final String message;
  final Map<String, dynamic>? data;

  @override
  Future<ApiResult<T>> post<T>(
    String path,
    Map<String, dynamic> body, [
    T Function(dynamic)? fromData,
  ]) async {
    if (path == '/api/auth/login') {
      final payload = data;
      return ApiResult<T>(
        code: code,
        message: message,
        data: (payload != null && fromData != null)
            ? fromData(payload)
            : null,
      );
    }
    return ApiResult<T>(code: 200, message: '操作成功');
  }
}

/// 保存文章时返回「登录失效」：真实后端是 HTTP 403 + 空响应体。
class _ExpiredArticleRepository extends ArticleRepository {
  _ExpiredArticleRepository()
    : super(ArticleApiService(ApiClient(baseUrl: 'https://example.test')));

  @override
  Future<ApiResult<void>> save(Article article) async {
    return const ApiResult<void>(code: 403, message: 'HTTP 403');
  }
}

AppDependencies _deps({
  required AuthLocalStore store,
  ApiClient? client,
  ArticleRepository? articleRepository,
}) {
  final api = client ?? _FakeLoginClient();
  return AppDependencies(
    apiClient: api,
    authRepository: AuthRepository(AuthApiService(api), store),
    articleRepository: articleRepository ?? ArticleRepository(ArticleApiService(api)),
    imageRepository: ImageRepository(ImageApiService(api)),
  );
}

Future<void> _sendDragEvent(String method, [Object? arguments]) async {
  final message = const StandardMethodCodec().encodeMethodCall(
    MethodCall(method, arguments),
  );
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage('desktop_drop', message, (_) {});
}

String _usernameText(WidgetTester tester) {
  final field = tester.widget<TextField>(find.byType(TextField).first);
  return field.controller?.text ?? '';
}

void main() {
  late Directory tempDir;
  late String markdownPath;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('addtoblog_login_test');
    markdownPath = '${tempDir.path}${Platform.pathSeparator}drag.md';
    File(markdownPath).writeAsStringSync('# 草稿标题\n\n正文。');
  });

  tearDown(() {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows 偶发句柄占用，忽略。
    }
  });

  testWidgets('未保持登录时，重启后用记住的用户名预填', (tester) async {
    final store = MemoryAuthLocalStore();
    await store.saveLastUsername('alice');

    await tester.pumpWidget(App(dependencies: _deps(store: store)));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPanel), findsOneWidget);
    expect(_usernameText(tester), 'alice');
  });

  testWidgets('登录失败时展示后端 message，并停留在登录页', (tester) async {
    final store = MemoryAuthLocalStore();
    final client = _FakeLoginClient(code: 401, message: '用户名或密码错误');

    await tester.pumpWidget(
      App(dependencies: _deps(store: store, client: client)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'alice');
    await tester.enterText(find.byType(TextField).at(1), 'wrong');
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.text('用户名或密码错误'), findsOneWidget);
    expect(find.byType(LoginPanel), findsOneWidget);
    expect(await store.readSession(), isNull);
  });

  testWidgets('登录成功后进入上传页并写入本地会话', (tester) async {
    final store = MemoryAuthLocalStore();
    final client = _FakeLoginClient(
      data: {'token': 'token-1', 'username': 'alice', 'role': 'ADMIN'},
    );

    await tester.pumpWidget(
      App(dependencies: _deps(store: store, client: client)),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'alice');
    await tester.enterText(find.byType(TextField).at(1), 'pw');
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPanel), findsNothing);
    expect(find.text('拖入 Markdown 文件'), findsOneWidget);
    expect(client.token, 'token-1');
    expect((await store.readSession())?.token, 'token-1');
  });

  testWidgets('发布时登录失效：回登录页提示，重新登录后草稿还在', (tester) async {
    final store = MemoryAuthLocalStore();
    await store.saveSession(
      const SavedAuthSession(token: 'expired', username: 'alice', role: 'ADMIN'),
    );

    final client = _FakeLoginClient(
      data: {'token': 'token-2', 'username': 'alice', 'role': 'ADMIN'},
    );

    await tester.pumpWidget(
      App(
        dependencies: _deps(
          store: store,
          client: client,
          articleRepository: _ExpiredArticleRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 拖入 Markdown 进入编辑页
    await _sendDragEvent('entered', <double>[600, 400]);
    await tester.pump();
    await tester.runAsync(() async {
      await _sendDragEvent('performOperation', <String>[markdownPath]);
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.byType(EditorPanel), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '发布文章'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginPanel), findsOneWidget);
    expect(find.text('登录已过期，请重新登录'), findsOneWidget);
    expect(await store.readSession(), isNull);

    await tester.enterText(find.byType(TextField).at(1), 'pw');
    await tester.tap(find.widgetWithText(FilledButton, '登录'));
    await tester.pumpAndSettle();

    // 重新登录后直接回到编辑页，标题与正文都还在
    expect(find.byType(EditorPanel), findsOneWidget);
    expect(find.text('草稿标题'), findsOneWidget);
  });
}
