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

  test('整篇被 HTML 转义的旧数据会解回原始 HTML', () {
    const raw = '&lt;p&gt;风很大&lt;/p&gt;&lt;h2&gt;后来&lt;/h2&gt;';

    final html = articleContentToHtml(raw);

    expect(html, '<p>风很大</p><h2>后来</h2>');
  });

  test('markdown 夹带内联 HTML 时仍按 markdown 渲染', () {
    const raw = '## 标题<br>正文';

    final html = articleContentToHtml(raw);

    expect(html, contains('<h2>'));
    expect(html, contains('<br'));
  });

  test('压平的行内引用会补回换行并渲染成引用块', () {
    final html = articleContentToHtml('# 标题 &gt; 引用一句');

    expect(html, contains('<h1>'));
    expect(html, contains('<blockquote>'));
  });

  test('GFM 表格与任务列表可识别', () {
    const raw = '| 项目 | 状态 |\n| --- | --- |\n| 首页 | 完成 |\n\n- [x] 上线';

    final html = articleContentToHtml(raw);

    expect(html, contains('<table>'));
    expect(html, contains('type="checkbox"'));
  });
}
