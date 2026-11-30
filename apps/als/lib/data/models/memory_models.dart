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
  });

  final String? reply;
  final String? emotion;
  final int? status;
  final bool? recalled;
  final List<RecallItem> relatedMemories;

  static ChatReply fromJson(Map<String, dynamic> j) => ChatReply(
        reply: asStr(j['reply']),
        emotion: asStr(j['emotion']),
        status: asInt(j['status']),
        recalled: asBool(j['recalled']),
        relatedMemories: asMapList(j['relatedMemories']).map(RecallItem.fromJson).toList(),
      );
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

/// 图形验证码（后端 captcha：key + data URL 图片）。
class Captcha {
  const Captcha({required this.key, required this.image});

  final String key;
  final String image;

  static Captcha fromJson(Map<String, dynamic> j) => Captcha(
        key: asStr(j['key']) ?? '',
        image: asStr(j['image']) ?? '',
      );
}
