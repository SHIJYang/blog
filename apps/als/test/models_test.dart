import 'package:als/data/models/idea_models.dart';
import 'package:als/data/models/json.dart';
import 'package:als/data/models/memory_models.dart';
import 'package:als/data/models/public_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// 模型解析：字段名与后端 VO 一比一（从源码抄写的样例 JSON）。
void main() {
  test('MemoryListItem / MemoryNote 解析', () {
    final item = MemoryListItem.fromJson({
      'id': 28,
      'userId': 1,
      'username': 'sjy',
      'coverPhoto': '/api/memory/photo/5',
      'coverThumb': null,
      'autoTitle': '海边的一个下午',
      'diaryPreview': '风很大，但我们聊得很慢…',
      'status': 3,
      'privacy': 0,
      'kind': 1,
      'sealedAt': null,
      'emotions': '松弛,治愈',
      'messageCount': 6,
      'createTime': '2026-10-01T10:00:00',
      'finishTime': '2026-10-01T18:30:00',
    });
    expect(item.id, 28);
    expect(item.privacy, 0);
    expect(item.kind, 1);
    expect(item.status, 3);
    expect(item.emotionList, ['松弛', '治愈']);
    expect(item.messageCount, 6);
    expect(item.finishTime, DateTime(2026, 10, 1, 18, 30));
  });

  test('MemoryDetail 解析（note + messages + relatedMemories）', () {
    final detail = MemoryDetail.fromJson({
      'note': {
        'id': 9,
        'userId': 1,
        'coverPhoto': null,
        'autoTitle': '碎念一则',
        'finalDiary': null,
        'status': 2,
        'privacy': 2,
        'kind': 2,
        'emotions': '平淡',
      },
      'messages': [
        {
          'id': 1,
          'memoryId': 9,
          'msgType': 1,
          'content': '今天有点累',
          'imgUrl': null,
          'emotion': null,
        },
        {
          'id': 2,
          'memoryId': 9,
          'msgType': 2,
          'content': '累的时候就先歇歇。',
          'imgUrl': null,
          'emotion': '松弛',
        },
        {
          'id': 3,
          'memoryId': 9,
          'msgType': 3,
          'content': null,
          'imgUrl': '/api/memory/photo/8',
          'emotion': null,
        },
      ],
      'messageCount': 3,
      'relatedMemories': [],
    });
    expect(detail.note.privacy, 2);
    expect(detail.note.kind, 2);
    expect(detail.messages.length, 3);
    expect(detail.messages[2].isImage, isTrue);
    expect(detail.messageCount, 3);
  });

  test('ChatReply 解析（召回提示）', () {
    final reply = ChatReply.fromJson({
      'reply': '想起你上个月也写过一次。',
      'emotion': '想念',
      'status': 2,
      'recalled': true,
      'toolsUsed': ['search_memories', 'search_ideas'],
      'relatedMemories': [
        {
          'memoryId': 3,
          'title': '旧巷',
          'snippet': '那天也是雨天…',
          'emotion': '想念',
          'score': 0.82,
        },
      ],
    });
    expect(reply.recalled, isTrue);
    expect(reply.relatedMemories.first.score, closeTo(0.82, 1e-9));
    expect(reply.toolsUsed, ['search_memories', 'search_ideas']);
  });

  test('TimelineGroup / EmotionStat / PinStatus / SealToken 解析', () {
    final group = TimelineGroup.fromJson({
      'year': 2026,
      'month': 10,
      'count': 2,
      'memories': [
        {'id': 1, 'status': 3, 'privacy': 1, 'kind': 2, 'messageCount': 0},
      ],
    });
    expect(group.year, 2026);
    expect(group.memories.first.kind, 2);

    final stat = EmotionStat.fromJson({'emotion': '松弛', 'count': 12});
    expect(stat.count, 12);

    final pin = PinStatus.fromJson({
      'hasPin': true,
      'locked': false,
      'lockedUntil': '',
      'unlocked': true,
    });
    expect(pin.hasPin, isTrue);
    expect(pin.unlocked, isTrue);
    expect(pin.lockedUntil, isNull);

    final seal = SealToken.fromJson({'token': 'abc123', 'expiresIn': 300});
    expect(seal.expiresIn, 300);
  });

  test('PageResult 解析 MyBatis-Plus Page 结构', () {
    final page = PageResult.fromJson({
      'records': [
        {'id': 1, 'title': '公开记忆', 'diary': '正文', 'authorNickname': '施景阳'},
      ],
      'total': 1,
      'size': 10,
      'current': 1,
      'pages': 1,
    }, PublicMemory.fromJson);
    expect(page.records.first.authorNickname, '施景阳');
    expect(page.total, 1);
  });

  test('公开文章解析（分类/标签取 name）', () {
    final article = PublicArticle.fromJson({
      'id': 17,
      'authorName': '施景阳',
      'title': '海边的下午',
      'content': '<p>风很大。</p><h2>后来</h2>',
      'summary': '一句话摘要',
      'coverImage': '/api/memory/photo/5',
      'views': 12,
      'sourceMemoryId': 28,
      'createTime': '2026-10-01T18:30:00',
      'categories': [
        {'id': 2, 'name': '拾光记忆'},
      ],
      'tags': [
        {'id': 3, 'name': '海边'},
      ],
    });
    expect(article.id, 17);
    expect(article.views, 12);
    expect(article.sourceMemoryId, 28);
    expect(article.categories, ['拾光记忆']);
    expect(article.tags, ['海边']);
  });

  test('Idea / IdeaColumn / IdeaAnalysis 解析', () {
    final idea = Idea.fromJson({
      'id': 7,
      'content': '做一个拾光客户端',
      'state': 'incubating',
      'stateName': '发酵',
      'isTerminal': 0,
      'priority': 3,
      'tags': 'flutter,idea',
      'source': 2,
      'sourceInsightId': 32,
      'allowedTargets': ['validating', 'seed', 'dormant'],
    });
    expect(idea.state, 'incubating');
    expect(idea.tagList, ['flutter', 'idea']);
    expect(idea.fromInsight, isTrue);
    expect(idea.sourceInsightId, 32);
    expect(idea.allowedTargets, contains('validating'));

    final analysis = IdeaAnalysis.fromJson({
      'id': 1,
      'kind': 'analyze',
      'model': 'agnes-2.5-flash',
      'promptScene': 'idea_analyze',
      'degraded': 1,
      'result': {
        'degraded': true,
        'raw': '原始输出……',
        'message': 'JSON 解析失败，已保留原文',
      },
      'createTime': '2026-10-28T12:00:00',
    });
    expect(analysis.degraded, isTrue);
    expect(analysis.rawText, '原始输出……');
    expect(analysis.section('claims'), isEmpty);

    final ok = IdeaAnalysis.fromJson({
      'id': 2,
      'kind': 'challenge',
      'degraded': 0,
      'result': {
        'claims': ['想法成立的前提是每天都能写'],
        'assumptions': ['用户有稳定网络'],
        'risks': [],
        'questions': ['如果一个月没写会怎样？'],
      },
    });
    expect(ok.section('claims'), hasLength(1));
    expect(ok.section('risks'), isEmpty);
  });
}
