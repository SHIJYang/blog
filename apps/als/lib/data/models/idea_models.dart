import 'json.dart';

/// 六态之一（后端 idea_state）。
///
/// 种子数据：seed 种子 / incubating 发酵 / validating 验证 / acting 行动 /
/// crystallized 结晶(终态) / dormant 休眠(终态)。
class IdeaStateInfo {
  const IdeaStateInfo({
    required this.code,
    required this.name,
    required this.sort,
    required this.isTerminal,
    this.color,
  });

  final String code;
  final String name;
  final int sort;
  final bool isTerminal;
  final String? color;

  static IdeaStateInfo fromJson(Map<String, dynamic> j) => IdeaStateInfo(
        code: asStr(j['code']) ?? '',
        name: asStr(j['name']) ?? '',
        sort: asInt(j['sort']) ?? 0,
        isTerminal: (asInt(j['isTerminal']) ?? 0) == 1,
        color: asStr(j['color']),
      );
}

/// 看板列（后端 board 返回的列结构）。
class IdeaColumn {
  const IdeaColumn({
    required this.code,
    required this.name,
    required this.sort,
    required this.isTerminal,
    required this.count,
    required this.ideas,
  });

  final String code;
  final String name;
  final int sort;
  final bool isTerminal;
  final int count;
  final List<Idea> ideas;

  static IdeaColumn fromJson(Map<String, dynamic> j) => IdeaColumn(
        code: asStr(j['code']) ?? '',
        name: asStr(j['name']) ?? '',
        sort: asInt(j['sort']) ?? 0,
        isTerminal: (asInt(j['isTerminal']) ?? 0) == 1,
        count: asInt(j['count']) ?? 0,
        ideas: asMapList(j['ideas']).map(Idea.fromJson).toList(),
      );
}

/// 想法（后端 IdeaVo）。迁移合法性只信 [allowedTargets]（状态机表驱动），客户端不写死边。
class Idea {
  const Idea({
    required this.id,
    this.username,
    required this.content,
    required this.state,
    this.stateName,
    this.stateColor,
    required this.isTerminal,
    required this.priority,
    this.tags,
    required this.source,
    this.sourceInsightId,
    this.createTime,
    this.updateTime,
    required this.allowedTargets,
  });

  final int id;
  final String? username;
  final String content;
  final String state;
  final String? stateName;
  final String? stateColor;
  final bool isTerminal;
  final int priority;
  final String? tags;
  final int source; // 1 手写 / 2 闪光点升级
  final int? sourceInsightId;
  final DateTime? createTime;
  final DateTime? updateTime;
  final List<String> allowedTargets;

  List<String> get tagList => (tags ?? '')
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  bool get fromInsight => source == 2;

  static Idea fromJson(Map<String, dynamic> j) => Idea(
        id: asInt(j['id']) ?? 0,
        username: asStr(j['username']),
        content: asStr(j['content']) ?? '',
        state: asStr(j['state']) ?? '',
        stateName: asStr(j['stateName']),
        stateColor: asStr(j['stateColor']),
        isTerminal: (asInt(j['isTerminal']) ?? 0) == 1,
        priority: asInt(j['priority']) ?? 0,
        tags: asStr(j['tags']),
        source: asInt(j['source']) ?? 1,
        sourceInsightId: asInt(j['sourceInsightId']),
        createTime: asDate(j['createTime']),
        updateTime: asDate(j['updateTime']),
        allowedTargets: (j['allowedTargets'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      );
}

/// 关系图谱（后端 /api/idea/graph）。
class IdeaGraph {
  const IdeaGraph({
    required this.nodes,
    required this.edges,
    required this.source,
  });

  final List<IdeaGraphNode> nodes;
  final List<IdeaGraphEdge> edges;

  /// relation / tag / mixed：边来自关系表、标签兜底或两者混合。
  final String source;

  static IdeaGraph fromJson(Map<String, dynamic> j) => IdeaGraph(
        nodes: asMapList(j['nodes']).map(IdeaGraphNode.fromJson).toList(),
        edges: asMapList(j['edges']).map(IdeaGraphEdge.fromJson).toList(),
        source: asStr(j['source']) ?? 'relation',
      );
}

class IdeaGraphNode {
  const IdeaGraphNode({
    required this.id,
    required this.title,
    required this.state,
    required this.priority,
    required this.tags,
  });

  final int id;
  final String title;
  final String state;
  final int priority;
  final List<String> tags;

  static IdeaGraphNode fromJson(Map<String, dynamic> j) => IdeaGraphNode(
        id: asInt(j['id']) ?? 0,
        title: asStr(j['title']) ?? '',
        state: asStr(j['state']) ?? '',
        priority: asInt(j['priority']) ?? 0,
        tags: (j['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      );
}

class IdeaGraphEdge {
  const IdeaGraphEdge({
    required this.from,
    required this.to,
    required this.type,
    required this.weight,
  });

  final int from;
  final int to;
  final String type;
  final double weight;

  static IdeaGraphEdge fromJson(Map<String, dynamic> j) => IdeaGraphEdge(
        from: asInt(j['from']) ?? 0,
        to: asInt(j['to']) ?? 0,
        type: asStr(j['type']) ?? 'related',
        weight: (j['weight'] as num?)?.toDouble() ?? 1,
      );
}
/// 迁移流水（后端 IdeaTransition）。trigger：manual / ai / rule。
class IdeaTransition {
  const IdeaTransition({
    required this.id,
    required this.fromState,
    required this.toState,
    this.trigger,
    this.reason,
    this.createTime,
  });

  final int id;
  final String fromState;
  final String toState;
  final String? trigger;
  final String? reason;
  final DateTime? createTime;

  static IdeaTransition fromJson(Map<String, dynamic> j) => IdeaTransition(
        id: asInt(j['id']) ?? 0,
        fromState: asStr(j['fromState']) ?? '',
        toState: asStr(j['toState']) ?? '',
        trigger: asStr(j['trigger']),
        reason: asStr(j['reason']),
        createTime: asDate(j['createTime']),
      );
}

/// AI 分析 / 质疑记录（后端 analyses）。
///
/// result 正常为 {claims, assumptions, risks, questions}；
/// 降级时 degraded=1 且 result = {degraded: true, raw, message}。
class IdeaAnalysis {
  const IdeaAnalysis({
    required this.id,
    required this.kind,
    this.model,
    this.promptScene,
    required this.degraded,
    this.result,
    this.createTime,
  });

  final int id;
  final String kind; // analyze / challenge
  final String? model;
  final String? promptScene;
  final bool degraded;
  final Map<String, dynamic>? result;
  final DateTime? createTime;

  List<String> section(String key) {
    final v = result?[key];
    if (v is List) return v.map((e) => e.toString()).toList();
    return const [];
  }

  String? get rawText => result?['raw']?.toString();
  String? get degradeMessage => result?['message']?.toString();

  static IdeaAnalysis fromJson(Map<String, dynamic> j) => IdeaAnalysis(
        id: asInt(j['id']) ?? 0,
        kind: asStr(j['kind']) ?? 'analyze',
        model: asStr(j['model']),
        promptScene: asStr(j['promptScene']),
        degraded: (asInt(j['degraded']) ?? 0) == 1,
        result: j['result'] is Map<String, dynamic> ? j['result'] as Map<String, dynamic> : null,
        createTime: asDate(j['createTime']),
      );
}
