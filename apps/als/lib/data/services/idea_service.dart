import '../../core/network/api_client.dart';
import '../models/idea_models.dart';
import '../models/json.dart';

/// 念生域：/api/idea/**。
///
/// 状态迁移合法性由服务端状态机表驱动；客户端只信 [Idea.allowedTargets]，
/// 非法迁移后端回业务 409（卡片回弹 + 提示）。
class IdeaService {
  IdeaService(this._client);

  final ApiClient _client;

  /// GET /api/idea/states：六态字典（静态配置，本地缓存 1 天）。
  Future<List<IdeaStateInfo>> states() async {
    final data = await _client.get('/api/idea/states', cacheTtl: const Duration(days: 1));
    return asMapList(data).map(IdeaStateInfo.fromJson).toList();
  }

  /// GET /api/idea/board：六列看板（列按 sort，ideas 按优先级+时间）。
  Future<List<IdeaColumn>> board() async {
    final data = await _client.get('/api/idea/board');
    return asMapList(data).map(IdeaColumn.fromJson).toList();
  }

  /// POST /api/idea：新建（初始 seed，source=1）。
  Future<Idea> create({required String content, List<String> tags = const [], int priority = 0}) async {
    final data = await _client.post('/api/idea', body: {
      'content': content,
      if (tags.isNotEmpty) 'tags': tags,
      'priority': priority,
    });
    return Idea.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/idea/from-insight：闪光点升级为想法（复制非引用）。
  Future<Idea> fromInsight(int insightId) async {
    final data = await _client.post('/api/idea/from-insight', body: {'insightId': insightId});
    return Idea.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/idea/graph：关系图谱（idea_relation 边 + 共享标签兜底）。
  Future<IdeaGraph> graph() async {
    final data = await _client.get('/api/idea/graph');
    return IdeaGraph.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/idea/{id}。
  Future<Idea> get(int id) async {
    final data = await _client.get('/api/idea/$id');
    return Idea.fromJson(data as Map<String, dynamic>);
  }

  /// PUT /api/idea/{id}。
  Future<Idea> update(int id, {required String content, List<String> tags = const [], int priority = 0}) async {
    final data = await _client.put('/api/idea/$id', body: {
      'content': content,
      if (tags.isNotEmpty) 'tags': tags,
      'priority': priority,
    });
    return Idea.fromJson(data as Map<String, dynamic>);
  }

  /// DELETE /api/idea/{id}。
  Future<void> delete(int id) async {
    await _client.delete('/api/idea/$id');
  }

  /// PATCH /api/idea/{id}/move。非法迁移 → 业务 409。
  Future<Idea> move(int id, {required String toState, String? reason}) async {
    final data = await _client.patch('/api/idea/$id/move', body: {
      'toState': toState,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    return Idea.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/idea/{id}/history：迁移流水（倒序，可完整回放）。
  Future<List<IdeaTransition>> history(int id) async {
    final data = await _client.get('/api/idea/$id/history');
    return asMapList(data).map(IdeaTransition.fromJson).toList();
  }

  /// POST /api/idea/{id}/analyze：AI 分析。
  Future<IdeaAnalysis> analyze(int id) async {
    final data = await _client.post('/api/idea/$id/analyze', body: <String, dynamic>{});
    return IdeaAnalysis.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/idea/{id}/challenge：AI 质疑。
  Future<IdeaAnalysis> challenge(int id) async {
    final data = await _client.post('/api/idea/$id/challenge', body: <String, dynamic>{});
    return IdeaAnalysis.fromJson(data as Map<String, dynamic>);
  }

  /// GET /api/idea/{id}/analyses?kind=：历史分析记录（倒序）。
  Future<List<IdeaAnalysis>> analyses(int id, {String? kind}) async {
    final data = await _client.get('/api/idea/$id/analyses', query: {
      'kind': ?kind,
    });
    return asMapList(data).map(IdeaAnalysis.fromJson).toList();
  }
}
