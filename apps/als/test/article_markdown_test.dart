import 'package:flutter_test/flutter_test.dart';

import 'package:als/core/utils/article_markdown.dart';

void main() {
  test('markdown 标题 / 加粗 / 引用会转成 HTML 标签', () {
    const raw = '# 标题\r\n\r\n&gt; 引用\r\n\r\n**重点**';

    final html = articleContentToHtml(raw);

    expect(html, contains('<h1>标题</h1>'));
    expect(html, contains('<blockquote>'));
    expect(html, contains('<strong>重点</strong>'));
    expect(html, isNot(contains('&gt;')));
  });

  test('富文本 HTML 原样返回', () {
    const raw = '<p>正文</p><img src="/api/memory/photo/1">';

    expect(articleContentToHtml(raw), raw);
  });

  test('压平的单行 markdown 会补回标题换行', () {
    final html = articleContentToHtml('# 标题 正文一句 ## 小节 内容');

    expect(html, contains('<h1>'));
    expect(html, contains('<h2>'));
  });

  test('空内容返回空串', () {
    expect(articleContentToHtml('   '), '');
  });
}
