import 'json.dart';

/// 记忆 / 碎念实体（后端 MemoryNote，一比一）。
///
/// - privacy：0 公开 / 1 私密 / 2 封存
/// - kind：1 照片记忆 / 2 纯文本碎念 / 3 心境随笔
/// - status：1 未开始 / 2 对话中 / 3 已成念 / 4 已废弃
class MemoryNote {
  const MemoryNote({
    required this.id,
    this.coverPhoto,
    this.coverThumb,
    this.autoTitle,
    this.finalDiary,
    required this.status,
    required this.privacy,
    required this.kind,
    this.finishTime,
    this.createTime,
    this.updateTime,
    this.emotions,
    this.sediment,
  });

  final int id;
  final String? coverPhoto;
  final String? coverThumb;
  final String? autoTitle;
  final String? finalDiary;
  final int status;
  final int privacy;
  final int kind;
  final DateTime? finishTime;
  final DateTime? createTime;
  final DateTime? updateTime;

  /// 三级沉淀：light 轻沉淀 / deep 深沉淀 / time 时光沉淀；未凝聚为 null。
  final String? sediment;

  int get sedimentLevel => switch (sediment) {
        'time' => 3,
        'deep' => 2,
        'light' => 1,
        _ => 0,
      };

  String get sedimentLabel => switch (sediment) {
        'time' => '时光沉淀',
        'deep' => '深沉淀',
        'light' => '轻沉淀',
        _ => '',
      };

  /// emotions 在实体上是逗号分隔字符串（DB text[]）。
  final String? emotions;

  List<String> get emotionList => (emotions ?? '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  static MemoryNote fromJson(Map<String, dynamic> j) => MemoryNote(
        id: asInt(j['id']) ?? 0,
        coverPhoto: asStr(j['coverPhoto']),
        coverThumb: asStr(j['coverThumb']),
        autoTitle: asStr(j['autoTitle']),
        finalDiary: asStr(j['finalDiary']),
        status: asInt(j['status']) ?? 1,
        privacy: asInt(j['privacy']) ?? 1,
        kind: asInt(j['kind']) ?? 1,
        finishTime: asDate(j['finishTime']),
        createTime: asDate(j['createTime']),
        updateTime: asDate(j['updateTime']),
        emotions: asStr(j['emotions']),
        sediment: asStr(j['sediment']),
      );
}

/// 列表项（后端 MemoryListVo）。
class MemoryListItem {
  const MemoryListItem({
    required this.id,
    this.username,
    this.coverPhoto,
    this.coverThumb,
    this.autoTitle,
    this.diaryPreview,
    required this.status,
    required this.privacy,
    required this.kind,
    this.emotions,
    required this.messageCount,
    this.createTime,
    this.finishTime,
    this.sediment,
  });

  final int id;
  final String? username;
  final String? coverPhoto;
  final String? coverThumb;
  final String? autoTitle;
  final String? diaryPreview;
  final int status;
  final int privacy;
  final int kind;
  final String? emotions;
  final int messageCount;
  final DateTime? createTime;
  final DateTime? finishTime;

  /// 三级沉淀：light / deep / time；未凝聚为 null。
  final String? sediment;

  int get sedimentLevel => switch (sediment) {
        'time' => 3,
        'deep' => 2,
        'light' => 1,
        _ => 0,
      };

  String get sedimentLabel => switch (sediment) {
        'time' => '时光沉淀',
        'deep' => '深沉淀',
        'light' => '轻沉淀',
        _ => '',
      };

  List<String> get emotionList => (emotions ?? '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  static MemoryListItem fromJson(Map<String, dynamic> j) => MemoryListItem(
        id: asInt(j['id']) ?? 0,
        username: asStr(j['username']),
        coverPhoto: asStr(j['coverPhoto']),
        coverThumb: asStr(j['coverThumb']),
        autoTitle: asStr(j['autoTitle']),
        diaryPreview: asStr(j['diaryPreview']),
        status: asInt(j['status']) ?? 1,
        privacy: asInt(j['privacy']) ?? 1,
        kind: asInt(j['kind']) ?? 1,
        emotions: asStr(j['emotions']),
        messageCount: asInt(j['messageCount']) ?? 0,
        createTime: asDate(j['createTime']),
        finishTime: asDate(j['finishTime']),
        sediment: asStr(j['sediment']),
      );
}

/// 对话消息（后端 MemoryMessage）。
///
/// msgType：1 用户文字 / 2 AI 文字 / 3 用户图片。
class MemoryMessage {
  const MemoryMessage({
    required this.id,
    required this.msgType,
    this.content,
    this.imgUrl,
    this.emotion,
    this.createTime,
  });

  final int id;
  final int msgType;
  final String? content;
  final String? imgUrl;
  final String? emotion;
  final DateTime? createTime;

  bool get isUser => msgType == 1;
  bool get isAi => msgType == 2;
  bool get isImage => msgType == 3;

  static MemoryMessage fromJson(Map<String, dynamic> j) => MemoryMessage(
        id: asInt(j['id']) ?? 0,
        msgType: asInt(j['msgType']) ?? 1,
        content: asStr(j['content']),
        imgUrl: asStr(j['imgUrl']),
        emotion: asStr(j['emotion']),
        createTime: asDate(j['createTime']),
      );
}

/// AI 召回提示（后端 RecallVo）。
class RecallItem {
  const RecallItem({
    required this.memoryId,
    this.title,
    this.snippet,
    this.emotion,
    this.score,
  });

  final int memoryId;
  final String? title;
  final String? snippet;
  final String? emotion;
  final double? score;

  static RecallItem fromJson(Map<String, dynamic> j) => RecallItem(
        memoryId: asInt(j['memoryId']) ?? 0,
        title: asStr(j['title']),
        snippet: asStr(j['snippet']),
        emotion: asStr(j['emotion']),
        score: (j['score'] as num?)?.toDouble(),
      );
}

/// 详情（后端 MemoryDetailVo：note + messages + relatedMemories）。
class MemoryDetail {
  const MemoryDetail({
    required this.note,
    required this.messages,
    required this.messageCount,
    required this.relatedMemories,
  });

  final MemoryNote note;
  final List<MemoryMessage> messages;
  final int messageCount;
  final List<RecallItem> relatedMemories;

  static MemoryDetail fromJson(Map<String, dynamic> j) => MemoryDetail(
        note: MemoryNote.fromJson((j['note'] as Map<String, dynamic>?) ?? const {}),
        messages: asMapList(j['messages']).map(MemoryMessage.fromJson).toList(),
        messageCount: asInt(j['messageCount']) ?? 0,
        relatedMemories: asMapList(j['relatedMemories']).map(RecallItem.fromJson).toList(),
      );
}

/// 对话回复（后端 ChatReplyVo）。
class ChatReply {
  const ChatReply({
    this.reply,
    this.emotion,
    this.status,
    this.recalled,
    required this.relatedMemories,
    this.toolsUsed = const [],
  });

  final String? reply;
  final String? emotion;
  final int? status;
  final bool? recalled;
  final List<RecallItem> relatedMemories;

  /// Agent 本轮调用过的只读工具名（search_memories / list_recent_memories / search_ideas）。
  final List<String> toolsUsed;

  static ChatReply fromJson(Map<String, dynamic> j) {
    final rawTools = j['toolsUsed'];
    return ChatReply(
      reply: asStr(j['reply']),
      emotion: asStr(j['emotion']),
      status: asInt(j['status']),
      recalled: asBool(j['recalled']),
      relatedMemories: asMapList(j['relatedMemories']).map(RecallItem.fromJson).toList(),
      toolsUsed: rawTools is List
          ? rawTools.map((item) => item.toString()).where((item) => item.isNotEmpty).toList()
          : const [],
    );
  }
}

/// 闪光点（后端 MemoryInsight）。source：1 AI / 2 用户。
class MemoryInsight {
  const MemoryInsight({
    required this.id,
    required this.memoryId,
    this.content,
    this.emotion,
    required this.source,
    this.createTime,
  });

  final int id;
  final int memoryId;
  final String? content;
  final String? emotion;
  final int source;
  final DateTime? createTime;

  static MemoryInsight fromJson(Map<String, dynamic> j) => MemoryInsight(
        id: asInt(j['id']) ?? 0,
        memoryId: asInt(j['memoryId']) ?? 0,
        content: asStr(j['content']),
        emotion: asStr(j['emotion']),
        source: asInt(j['source']) ?? 2,
        createTime: asDate(j['createTime']),
      );
}

/// 统计（后端 MemoryStatVo）。
class MemoryStat {
  const MemoryStat({
    required this.continueDays,
    required this.totalMemory,
    this.lastRecordTime,
    required this.chattingCount,
  });

  final int continueDays;
  final int totalMemory;
  final DateTime? lastRecordTime;
  final int chattingCount;

  static MemoryStat fromJson(Map<String, dynamic> j) => MemoryStat(
        continueDays: asInt(j['continueDays']) ?? 0,
        totalMemory: asInt(j['totalMemory']) ?? 0,
        lastRecordTime: asDate(j['lastRecordTime']),
        chattingCount: asInt(j['chattingCount']) ?? 0,
      );
}

/// 时光轴分组（后端 timeline：按 finish_time 年月倒序）。
class TimelineGroup {
  const TimelineGroup({
    required this.year,
    required this.month,
    required this.count,
    required this.memories,
  });

  final int year;
  final int month;
  final int count;
  final List<MemoryListItem> memories;

  static TimelineGroup fromJson(Map<String, dynamic> j) => TimelineGroup(
        year: asInt(j['year']) ?? 0,
        month: asInt(j['month']) ?? 0,
        count: asInt(j['count']) ?? 0,
        memories: asMapList(j['memories']).map(MemoryListItem.fromJson).toList(),
      );
}

/// 情绪统计（后端 emotion/stats）。
class EmotionStat {
  const EmotionStat({required this.emotion, required this.count});

  final String emotion;
  final int count;

  static EmotionStat fromJson(Map<String, dynamic> j) => EmotionStat(
        emotion: asStr(j['emotion']) ?? '',
        count: asInt(j['count']) ?? 0,
      );
}

/// PIN 状态（后端 pin/status）。
class PinStatus {
  const PinStatus({
    required this.hasPin,
    required this.locked,
    required this.unlocked,
    this.lockedUntil,
  });

  final bool hasPin;
  final bool locked;
  final bool unlocked;
  final DateTime? lockedUntil;

  static PinStatus fromJson(Map<String, dynamic> j) => PinStatus(
        hasPin: asBool(j['hasPin']) ?? false,
        locked: asBool(j['locked']) ?? false,
        unlocked: asBool(j['unlocked']) ?? false,
        lockedUntil: asDate(j['lockedUntil']),
      );
}

/// 解锁令牌响应（后端 pin/verify）。
class SealToken {
  const SealToken({required this.token, required this.expiresIn});

  final String token;
  final int expiresIn;

  static SealToken fromJson(Map<String, dynamic> j) => SealToken(
        token: asStr(j['token']) ?? '',
        expiresIn: asInt(j['expiresIn']) ?? 300,
      );
}

/// 年度报告（后端 annual）。
class AnnualReport {
  const AnnualReport({
    required this.year,
    required this.memory,
    required this.publicPart,
    required this.ideaStates,
  });

  final int year;
  final AnnualMemory memory;
  final AnnualPublic publicPart;
  final List<AnnualIdeaState> ideaStates;

  static AnnualReport fromJson(Map<String, dynamic> j) => AnnualReport(
        year: asInt(j['year']) ?? DateTime.now().year,
        memory: AnnualMemory.fromJson((j['memory'] as Map<String, dynamic>?) ?? const {}),
        publicPart: AnnualPublic.fromJson((j['public'] as Map<String, dynamic>?) ?? const {}),
        ideaStates: asMapList((j['idea'] as Map<String, dynamic>?)?['distribution'])
            .map(AnnualIdeaState.fromJson)
            .toList(),
      );
}

class AnnualMemory {
  const AnnualMemory({
    required this.total,
    required this.messageCount,
    required this.months,
    required this.topEmotions,
    this.peakMonth,
    required this.highlights,
  });

  final int total;
  final int messageCount;
  final List<AnnualMonth> months;
  final List<EmotionStat> topEmotions;
  final int? peakMonth;
  final List<AnnualHighlight> highlights;

  static AnnualMemory fromJson(Map<String, dynamic> j) => AnnualMemory(
        total: asInt(j['total']) ?? 0,
        messageCount: asInt(j['messageCount']) ?? 0,
        months: asMapList(j['months']).map(AnnualMonth.fromJson).toList(),
        topEmotions: asMapList(j['topEmotions']).map(EmotionStat.fromJson).toList(),
        peakMonth: asInt(j['peakMonth']),
        highlights: asMapList(j['highlights']).map(AnnualHighlight.fromJson).toList(),
      );
}

class AnnualMonth {
  const AnnualMonth({required this.month, required this.count});

  final int month;
  final int count;

  static AnnualMonth fromJson(Map<String, dynamic> j) => AnnualMonth(
        month: asInt(j['month']) ?? 0,
        count: asInt(j['count']) ?? 0,
      );
}

class AnnualHighlight {
  const AnnualHighlight({
    required this.id,
    this.title,
    this.emotions,
    this.time,
  });

  final int id;
  final String? title;
  final String? emotions;
  final DateTime? time;

  static AnnualHighlight fromJson(Map<String, dynamic> j) => AnnualHighlight(
        id: asInt(j['id']) ?? 0,
        title: asStr(j['title']),
        emotions: asStr(j['emotions']),
        time: asDate(j['time']),
      );
}

class AnnualPublic {
  const AnnualPublic({required this.articleCount, required this.views});

  final int articleCount;
  final int views;

  static AnnualPublic fromJson(Map<String, dynamic> j) => AnnualPublic(
        articleCount: asInt(j['articleCount']) ?? 0,
        views: asInt(j['views']) ?? 0,
      );
}

class AnnualIdeaState {
  const AnnualIdeaState({required this.state, required this.count});

  final String state;
  final int count;

  static AnnualIdeaState fromJson(Map<String, dynamic> j) => AnnualIdeaState(
        state: asStr(j['state']) ?? '',
        count: asInt(j['count']) ?? 0,
      );
}

/// 阶段性状态（后端 phase）。
class PhaseState {
  const PhaseState({
    required this.days,
    required this.statement,
    required this.source,
    this.generatedAt,
    required this.segments,
  });

  final int days;
  final String statement;
  final String source; // ai / fallback / empty
  final DateTime? generatedAt;
  final List<PhaseSegment> segments;

  static PhaseState fromJson(Map<String, dynamic> j) => PhaseState(
        days: asInt(j['days']) ?? 30,
        statement: asStr(j['statement']) ?? '',
        source: asStr(j['source']) ?? 'fallback',
        generatedAt: asDate(j['generatedAt']),
        segments: asMapList(j['segments']).map(PhaseSegment.fromJson).toList(),
      );
}

class PhaseSegment {
  const PhaseSegment({
    required this.start,
    required this.end,
    required this.memoryCount,
    required this.emotions,
    required this.titles,
  });

  final String start;
  final String end;
  final int memoryCount;
  final List<EmotionStat> emotions;
  final List<String> titles;

  static PhaseSegment fromJson(Map<String, dynamic> j) => PhaseSegment(
        start: asStr(j['start']) ?? '',
        end: asStr(j['end']) ?? '',
        memoryCount: asInt(j['memoryCount']) ?? 0,
        emotions: asMapList(j['emotions']).map(EmotionStat.fromJson).toList(),
        titles: (j['titles'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      );
}

/// 记忆转草稿结果（后端 to-article）。
class DraftResult {
  const DraftResult({required this.articleId, this.title, required this.created});

  final int articleId;
  final String? title;
  final bool created;

  static DraftResult fromJson(Map<String, dynamic> j) => DraftResult(
        articleId: asInt(j['articleId']) ?? 0,
        title: asStr(j['title']),
        created: asBool(j['created']) ?? false,
      );
}
