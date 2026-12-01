import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:addtoblog/domain/entities/article.dart';
import 'package:addtoblog/presentation/panels/editor_panel.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: SizedBox.expand(child: child)),
);

/// 默认测试画布只有 800x600，表单会被挤到屏幕外。
/// 宽度取 700（< 860 断点）：只渲染表单，不挂载预览区的 MarkdownWidget。
void _useDesktopCanvas(WidgetTester tester) {
  tester.view.physicalSize = const Size(700, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

EditorPanel _panel({
  String? coverImageUrl,
  VoidCallback? onPickCover,
  VoidCallback? onClearCover,
}) {
  return EditorPanel(
    titleController: TextEditingController(text: '示例文章'),
    summaryController: TextEditingController(text: '一段摘要'),
    content: '# 示例\n\n正文',
    fileName: 'demo.md',
    status: ArticleStatus.published,
    allowComment: true,
    submitting: false,
    coverImageUrl: coverImageUrl,
    coverFileName: coverImageUrl == null ? null : 'cover.png',
    onPickCover: onPickCover,
    onCoverDropped: onPickCover == null ? null : (_) {},
    onClearCover: onClearCover,
    onStatusChanged: (_) {},
    onAllowCommentChanged: (_) {},
    onPublish: () {},
    onCancel: () {},
  );
}

void main() {
  testWidgets('未设置封面图时显示选择区，点击触发选择回调', (tester) async {
    _useDesktopCanvas(tester);
    var picked = 0;
    await tester.pumpWidget(_wrap(_panel(onPickCover: () => picked++)));
    await tester.pumpAndSettle();

    expect(find.text('封面图'), findsOneWidget);
    expect(find.text('拖入或点击选择封面图'), findsOneWidget);

    await tester.tap(find.text('拖入或点击选择封面图'));
    await tester.pumpAndSettle();

    expect(picked, 1);
    // 预览区的 visibility_detector 会排一个 500ms 定时器，收尾时排空。
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('已有封面图时显示预览与移除按钮', (tester) async {
    _useDesktopCanvas(tester);
    var cleared = 0;
    await tester.pumpWidget(
      _wrap(
        _panel(
          coverImageUrl: 'https://example.test/cover.png',
          onPickCover: () {},
          onClearCover: () => cleared++,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('cover.png'), findsOneWidget);

    await tester.tap(find.text('移除'));
    await tester.pumpAndSettle();

    expect(cleared, 1);
    await tester.pump(const Duration(seconds: 1));
  });
}
