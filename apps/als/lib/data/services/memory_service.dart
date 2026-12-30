import 'dart:convert';
import 'dart:typed_data';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../models/json.dart';
import '../models/memory_models.dart';

/// 拾光域：/api/memory/**。
///
/// 隐私规则、封存排除都在服务端收口（MemoryVisibilityService）；
/// 封存记忆的读取走 [ApiClient] 的 `sealed: true`（X-Sealed-Token）。
class MemoryService {
  MemoryService(this._client);

  final ApiClient _client;

  // ---------------- 列表 / 搜索 / 详情 ----------------

  /// GET /api/memory/list（分页 + 可选 status/order 过滤）。
  ///
  /// 解锁封存后查列表 / 时光轴时传 `sealed: true`（带 X-Sealed-Token，
  /// 服务端才会把封存记忆算进本人可见范围）。
  Future<PageResult<MemoryListItem>> list({
    int current = 1,
    int size = 10,
    int? status,
    String? order,
    bool sealed = false,
  }) async {
    final data = await _client.get('/api/memory/list', query: {
      'current': '$current',
      'size': '$size',
      'status': ?(status == null ? null : '$status'),
      'order': ?order,
    }, sealed: sealed);
    return PageResult.fromJson(data, MemoryListItem.fromJson);
  }

  /// GET /api/memory/search。解锁封存后传 sealed: true。
  Future<PageResult<MemoryListItem>> search(
    String keyword, {
    int current = 1,
    int size = 10,
    bool sealed = false,
  }) async {
    final data = await _client.get('/api/memory/search', query: {
      'keyword': keyword,
      'current': '$current',
      'size': '$size',
    }, sealed: sealed);
    return PageResult.fromJson(data, MemoryListItem.fromJson);
  }

  /// GET /api/memory/detail?memoryId=。封存记忆需先过 PIN 门（sealed: true 带解锁头）。
  Future<MemoryDetail> detail(int memoryId, {bool sealed = false}) async {
    final data = await _client.get('/api/memory/detail', query: {'memoryId': '$memoryId'}, sealed: sealed);
    return MemoryDetail.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/memory/stat。
  Future<MemoryStat> stat() async {
    final data = await _client.get('/api/memory/stat');
    return MemoryStat.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/memory/timeline?year=&month=。解锁封存后传 sealed: true。
  Future<List<TimelineGroup>> timeline({int? year, int? month, bool sealed = false}) async {
    final data = await _client.get('/api/memory/timeline', query: {
      if (year != null) 'year': '$year',
      if (month != null) 'month': '$month',
    }, sealed: sealed);
    return asMapList(data).map(TimelineGroup.fromJson).toList();
  }

  /// GET /api/memory/on-this-day?date=yyyy-MM-dd。解锁封存后传 sealed: true。
  Future<List<MemoryListItem>> onThisDay({DateTime? date, bool sealed = false}) async {
    final d = date;
    final data = await _client.get('/api/memory/on-this-day', query: {
      if (d != null)
        'date': '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
    }, sealed: sealed);
    return asMapList(data).map(MemoryListItem.fromJson).toList();
  }

  // ---------------- 创建 / 碎念 ----------------

  /// POST /api/memory/fragment：纯文本碎念，一次输入即「已成念」。
  Future<MemoryNote> fragment({
    required String content,
    String? title,
    List<String> emotions = const [],
    int privacy = 1,
  }) async {
    final data = await _client.post('/api/memory/fragment', body: {
      'content': content,
      if (title != null && title.isNotEmpty) 'title': title,
      if (emotions.isNotEmpty) 'emotions': emotions,
      'privacy': privacy,
    });
    return MemoryNote.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/memory/chat/start：写下一句话 → 创建文字记忆并开启对话（status=1 未开始），
  /// 标题由 AI 生成；这句话随后由 [chatSend] 记为对话首条消息。
  Future<MemoryNote> createText(String content) async {
    final data = await _client.post('/api/memory/chat/start', body: {'content': content});
    return MemoryNote.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/memory/create：上传照片创建记忆（kind=1，status=1 未开始），
  /// 对齐 Android 参考：上传成功后立即进入对话页。
  Future<MemoryNote> createPhoto(Uint8List bytes, String filename) async {
    final data = await _client.postMultipart(
      '/api/memory/create',
      fileField: 'file',
      fileBytes: bytes,
      filename: filename,
    );
    return MemoryNote.fromJson(data as Map<String, dynamic>);
  }

  // ---------------- 对话 / 凝聚 ----------------

  /// GET /api/memory/ai/opening：进入对话时的开场白。失败返回空串（不打断页面）。
  /// 空对话的开场白按记忆固定，本地缓存 7 天，避免每次进入重复调 AI（封存不缓存）。
  Future<String> aiOpening(int memoryId, {bool sealed = false}) async {
    final data = await _client.get(
      '/api/memory/ai/opening',
      query: {'memoryId': '$memoryId'},
      sealed: sealed,
      cacheTtl: sealed ? null : const Duration(days: 7),
    );
    final m = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    return (m['opening'] ?? '').toString();
  }

  /// POST /api/memory/chat/send（非流式，保留给兼容/回退场景）。
  Future<ChatReply> chatSend(int memoryId, String content,
      {bool sealed = false}) async {
    final data = await _client.post('/api/memory/chat/send', body: {
      'memoryId': memoryId,
      'content': content,
    }, sealed: sealed);
    return ChatReply.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/memory/chat/send（SSE 流式）：
  /// - delta：实时回调 AI 文本增量
  /// - tool：实时回调 Agent 工具调用结果
  /// - done：返回最终 ChatReply（用于落库后的最终文本/召回/工具统计）
  /// - 非 SSE 响应（旧后端/测试 mock）自动按 JSON 回退。
  Future<ChatReply> chatSendStream(
    int memoryId,
    String content, {
    bool sealed = false,
    void Function(String delta)? onDelta,
    void Function(String name, bool ok)? onTool,
  }) async {
    final response = await _client.postStreaming(
      '/api/memory/chat/send',
      body: {'memoryId': memoryId, 'content': content, 'stream': true},
      sealed: sealed,
    );
    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    if (!contentType.contains('text/event-stream')) {
      final data = await _client.decodeStreamedJson(response);
      final reply = ChatReply.fromJson(
        Map<String, dynamic>.from(data as Map),
      );
      final text = reply.reply ?? '';
      if (text.isNotEmpty) onDelta?.call(text);
      return reply;
    }

    ChatReply? finalReply;
    ApiException? streamError;
    var eventName = 'message';
    var dataLines = <String>[];

    void dispatch() {
      if (dataLines.isEmpty) {
        eventName = 'message';
        return;
      }
      final raw = dataLines.join('\n');
      dataLines = <String>[];
      final currentEvent = eventName;
      eventName = 'message';
      if (raw.isEmpty) return;
      dynamic data;
      try {
        data = jsonDecode(raw);
      } catch (_) {
        data = raw;
      }
      if (currentEvent == 'delta' && data is Map) {
        final text = data['text'];
        if (text is String && text.isNotEmpty) onDelta?.call(text);
      } else if (currentEvent == 'tool' && data is Map) {
        final name = (data['name'] ?? '').toString();
        if (name.isNotEmpty) onTool?.call(name, data['ok'] == true);
      } else if (currentEvent == 'done' && data is Map) {
        finalReply = ChatReply.fromJson(Map<String, dynamic>.from(data));
      } else if (currentEvent == 'error') {
        final code = data is Map ? (data['code'] as num?)?.toInt() ?? 500 : 500;
        final message = data is Map ? (data['message'] ?? '').toString() : '';
        streamError = ApiException(
          code,
          message.isEmpty ? 'AI 服务暂时不可用' : message,
        );
      }
    }

    try {
      final lines = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      await for (final rawLine in lines) {
        final line = rawLine.endsWith('\r')
            ? rawLine.substring(0, rawLine.length - 1)
            : rawLine;
        if (line.isEmpty) {
          dispatch();
          continue;
        }
        if (line.startsWith(':')) continue;
        if (line.startsWith('event:')) {
          final name = line.substring(6).trim();
          eventName = name.isEmpty ? 'message' : name;
        } else if (line.startsWith('data:')) {
          var payload = line.substring(5);
          if (payload.startsWith(' ')) payload = payload.substring(1);
          dataLines.add(payload);
        }
      }
      dispatch();
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(ApiException.networkError, '流式响应中断：$e');
    }

    final error = streamError;
    if (error != null) throw error;
    final reply = finalReply;
    if (reply == null) {
      throw ApiException(ApiException.networkError, 'AI 回复中断，请重试');
    }
    return reply;
  }

  /// POST /api/memory/chat/img：对话里只发照片（AI 安静存档）。
  /// 封存记忆必须带 X-Sealed-Token（sealed: true）。
  Future<MemoryMessage> chatImage(int memoryId, Uint8List bytes, String filename,
      {bool sealed = false}) async {
    // multipart 请求同样带 Authorization；封存记忆带 X-Sealed-Token 头
    final data = await _client.postMultipart(
      '/api/memory/chat/img',
      fileField: 'file',
      fileBytes: bytes,
      filename: filename,
      fields: {'memoryId': '$memoryId'},
      sealed: sealed,
    );
    return MemoryMessage.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/memory/condense：凝聚生成私密日记。
  Future<MemoryNote> condense(int memoryId, {String? customTitle, bool sealed = false}) async {
    final data = await _client.post('/api/memory/condense', body: {
      'memoryId': memoryId,
      if (customTitle != null && customTitle.isNotEmpty) 'customTitle': customTitle,
    }, sealed: sealed);
    return MemoryNote.fromJson(data as Map<String, dynamic>);
  }

  // ---------------- 编辑 / 隐私 / 删除 ----------------

  /// POST /api/memory/update：标题 / 情绪 / 日记。封存记忆必须带 X-Sealed-Token。
  Future<MemoryNote> update({
    required int memoryId,
    String? autoTitle,
    List<String>? emotions,
    String? finalDiary,
    bool sealed = false,
  }) async {
    final data = await _client.post('/api/memory/update', body: {
      'memoryId': memoryId,
      'autoTitle': ?autoTitle,
      'emotions': ?emotions,
      'finalDiary': ?finalDiary,
    }, sealed: sealed);
    return MemoryNote.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/memory/privacy。设 0 会立即投影为博客公开文章（调用方必须先二次确认）。
  /// 从封存改回私密/公开时后端要求先解锁，需传 sealed: true。
  Future<MemoryNote> setPrivacy(int memoryId, int privacy, {bool sealed = false}) async {
    final data = await _client.post('/api/memory/privacy', body: {
      'memoryId': memoryId,
      'privacy': privacy,
    }, sealed: sealed);
    return MemoryNote.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/memory/abandon。
  Future<void> abandon(int memoryId) async {
    await _client.post('/api/memory/abandon', body: {'memoryId': memoryId});
  }

  // ---------------- 闪光点 ----------------

  Future<List<MemoryInsight>> insights(int memoryId, {bool sealed = false}) async {
    final data = await _client.get('/api/memory/insights', query: {'memoryId': '$memoryId'}, sealed: sealed);
    return asMapList(data).map(MemoryInsight.fromJson).toList();
  }

  Future<MemoryInsight> insightAdd(int memoryId, String content, {bool sealed = false}) async {
    final data = await _client.post('/api/memory/insight/add', body: {
      'memoryId': memoryId,
      'content': content,
    }, sealed: sealed);
    return MemoryInsight.fromJson(data as Map<String, dynamic>);
  }

  Future<void> insightDelete(int insightId) async {
    await _client.post('/api/memory/insight/delete', body: {'insightId': insightId});
  }

  // ---------------- 发布投影 ----------------

  /// POST /api/memory/publish（幂等）。返回 articleId。封存记忆需解锁。
  Future<int?> publish(int memoryId, {bool sealed = false}) async {
    final data = await _client.post('/api/memory/publish', body: {'memoryId': memoryId}, sealed: sealed);
    return asInt(data);
  }

  Future<int?> publishStatus(int memoryId) async {
    final data = await _client.get('/api/memory/publish-status', query: {'memoryId': '$memoryId'});
    return asInt(data);
  }

  // ---------------- 情绪 ----------------

  /// 情绪统计变化慢，本地缓存 5 分钟。
  Future<List<EmotionStat>> emotionStats() async {
    final data = await _client.get('/api/memory/emotion/stats', cacheTtl: const Duration(minutes: 5));
    return asMapList(data).map(EmotionStat.fromJson).toList();
  }

  // ---------------- 年度报告 / 阶段状态 ----------------

  /// GET /api/memory/annual?year=：年度报告（公私双轴）。
  /// 当年报告缓存 10 分钟，往年报告基本不变缓存 12 小时。
  Future<AnnualReport> annual(int year) async {
    final ttl = year == DateTime.now().year
        ? const Duration(minutes: 10)
        : const Duration(hours: 12);
    final data = await _client.get(
      '/api/memory/annual',
      query: {'year': '$year'},
      cacheTtl: ttl,
    );
    return AnnualReport.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/memory/phase?days=：阶段性状态聚合（服务端 6h 缓存）。
  /// 服务端本就 6h 才重算，本地缓存 1 小时减少重复请求。
  Future<PhaseState> phase({int days = 30}) async {
    final data = await _client.get(
      '/api/memory/phase',
      query: {'days': '$days'},
      cacheTtl: const Duration(hours: 1),
    );
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    return PhaseState.fromJson(map);
  }

  // ---------------- 记忆 ↔ 文章联动 ----------------

  /// POST /api/memory/to-article：私密日记 → AI 提炼 → 博客草稿（可重复调用，幂等更新）。
  Future<DraftResult> toDraft(int memoryId) async {
    final data = await _client.post('/api/memory/to-article', body: {'memoryId': memoryId});
    return DraftResult.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/memory/article-mine?articleId=：当前登录用户是否为该文章作者。
  Future<bool> articleMine(int articleId) async {
    final data = await _client.get('/api/memory/article-mine', query: {'articleId': '$articleId'});
    final map = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    return asBool(map['mine']) ?? false;
  }

  /// POST /api/memory/from-article：本人公开文章 → 私密记忆，返回 memoryId。
  Future<int?> fromArticle(int articleId) async {
    final data = await _client.post('/api/memory/from-article', body: {'articleId': articleId});
    return asInt((data as Map<String, dynamic>)['memoryId']);
  }

  // ---------------- PIN ----------------

  /// GET /api/memory/pin/status。`unlocked` 取决于当前请求是否带有效解锁令牌。
  Future<PinStatus> pinStatus({bool sealed = false}) async {
    final data = await _client.get('/api/memory/pin/status', sealed: sealed);
    return PinStatus.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/memory/pin/verify：成功返回 5 分钟滑动令牌。
  Future<SealToken> pinVerify(String pin) async {
    final data = await _client.post('/api/memory/pin/verify', body: {'pin': pin});
    return SealToken.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/memory/pin/set：4~6 位数字；重设会吊销所有已签发令牌。
  Future<void> pinSet(String pin) async {
    await _client.post('/api/memory/pin/set', body: {'pin': pin});
  }
}
