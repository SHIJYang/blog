import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/idea_models.dart';
import 'idea_detail_page.dart';
import 'niansheng_board_page.dart' show NianshengState, stateColorOf;
import '../widgets/states.dart';

/// 念生关系图谱：六态扇区环形布局，边来自 idea_relation（不足时以共享标签兜底）。
class IdeaGraphPage extends StatefulWidget {
  const IdeaGraphPage({super.key, required this.state});

  final NianshengState state;

  @override
  State<IdeaGraphPage> createState() => _IdeaGraphPageState();
}

class _IdeaGraphPageState extends State<IdeaGraphPage> {
  IdeaGraph? _graph;
  bool _loading = true;
  String? _error;
  int? _selectedId;

  static const _order = [
    'seed',
    'incubating',
    'validating',
    'acting',
    'crystallized',
    'dormant',
  ];
  static const _names = {
    'seed': '种子',
    'incubating': '发酵',
    'validating': '验证',
    'acting': '行动',
    'crystallized': '结晶',
    'dormant': '休眠',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final graph = await widget.state.service.graph();
      if (!mounted) return;
      setState(() {
        _graph = graph;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('关系图谱'),
        actions: [
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) return LoadStateView(error: _error, onRetry: _load);
    final graph = _graph;
    if (graph == null || graph.nodes.isEmpty) {
      return const EmptyState(
        message: '还没有想法。\n先去种下一个，图谱才有第一个节点。',
        icon: Icons.hub_outlined,
      );
    }

    final positions = _layout(graph);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            0,
          ),
          child: Row(
            children: [
              Text(
                '${graph.nodes.length} 个想法 · ${graph.edges.length} 条关系',
                style: Theme.of(context).textTheme.labelSmall,
              ),
              const Spacer(),
              Text(
                _sourceLabel(graph.source),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = math.min(
                  constraints.maxWidth,
                  math.max(constraints.maxHeight, 240.0),
                );
                return Center(
                  child: GestureDetector(
                    onTapUp: (details) => _onTapNode(
                      details.localPosition,
                      graph,
                      positions,
                      side,
                    ),
                    child: SizedBox(
                      width: side,
                      height: side,
                      child: CustomPaint(
                        painter: _GraphPainter(
                          graph: graph,
                          positions: positions,
                          selectedId: _selectedId,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                alignment: WrapAlignment.center,
                children: [
                  for (final code in _order)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: stateColorOf(code),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          _names[code] ?? code,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '点圆点查看想法',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _sourceLabel(String source) => switch (source) {
        'tag' => '关系来自共享标签',
        'mixed' => '关系表 + 标签补全',
        _ => '关系来自关系表',
      };

  Map<int, Offset> _layout(IdeaGraph graph) {
    final groups = <String, List<IdeaGraphNode>>{};
    for (final node in graph.nodes) {
      (groups[node.state] ??= []).add(node);
    }
    const sector = 2 * math.pi / 6;
    final positions = <int, Offset>{};
    for (var s = 0; s < _order.length; s += 1) {
      final nodes = groups[_order[s]] ?? const <IdeaGraphNode>[];
      if (nodes.isEmpty) continue;
      final start = -math.pi / 2 + s * sector;
      final usable = sector * 0.82;
      for (var i = 0; i < nodes.length; i += 1) {
        final ratio = (i + 0.5) / nodes.length;
        final angle = start + usable * ratio;
        final ring = nodes.length > 8 && i.isOdd ? 0.40 : 0.31;
        positions[nodes[i].id] = Offset(
          math.cos(angle) * ring,
          math.sin(angle) * ring,
        );
      }
    }
    return positions;
  }

  Offset _toCanvas(Offset unit, double side) {
    final center = Offset(side / 2, side / 2);
    final radius = side / 2 - 12;
    return center + Offset(unit.dx * radius, unit.dy * radius);
  }

  void _onTapNode(
    Offset local,
    IdeaGraph graph,
    Map<int, Offset> positions,
    double side,
  ) {
    int? nearest;
    var nearestDistance = double.infinity;
    for (final node in graph.nodes) {
      final unit = positions[node.id];
      if (unit == null) continue;
      final point = _toCanvas(unit, side);
      final distance = (point - local).distance;
      if (distance < nearestDistance) {
        nearest = node.id;
        nearestDistance = distance;
      }
    }
    if (nearest == null || nearestDistance > 24) {
      setState(() => _selectedId = null);
      return;
    }
    setState(() => _selectedId = nearest);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IdeaDetailPage(ideaId: nearest!, state: widget.state),
      ),
    );
  }
}

class _GraphPainter extends CustomPainter {
  _GraphPainter({
    required this.graph,
    required this.positions,
    this.selectedId,
  });

  final IdeaGraph graph;
  final Map<int, Offset> positions;
  final int? selectedId;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = side / 2 - 12;
    Offset project(Offset unit) =>
        center + Offset(unit.dx * radius, unit.dy * radius);

    final edgePaint = Paint()..style = PaintingStyle.stroke..strokeWidth = 1;
    for (final edge in graph.edges) {
      final fromUnit = positions[edge.from];
      final toUnit = positions[edge.to];
      if (fromUnit == null || toUnit == null) continue;
      final from = project(fromUnit);
      final to = project(toUnit);
      final control = Offset(
        (from.dx + to.dx) / 2 * 0.72 + center.dx * 0.28,
        (from.dy + to.dy) / 2 * 0.72 + center.dy * 0.28,
      );
      edgePaint.color = edge.type == 'tag'
          ? AppColors.textMuted.withValues(alpha: 0.22)
          : AppColors.primary.withValues(alpha: 0.35);
      edgePaint.strokeWidth = edge.type == 'tag' ? 0.8 : 1.2;
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..quadraticBezierTo(control.dx, control.dy, to.dx, to.dy);
      canvas.drawPath(path, edgePaint);
    }

    for (final node in graph.nodes) {
      final unit = positions[node.id];
      if (unit == null) continue;
      final point = project(unit);
      final color = stateColorOf(node.state);
      final nodeRadius = 4.0 + math.min(node.priority, 5) * 0.8;
      final selected = node.id == selectedId;
      canvas.drawCircle(
        point,
        nodeRadius + (selected ? 4 : 0),
        Paint()..color = color.withValues(alpha: selected ? 0.22 : 0.10),
      );
      canvas.drawCircle(
        point,
        nodeRadius,
        Paint()..color = color.withValues(alpha: selected ? 1 : 0.85),
      );
      if (selected) {
        canvas.drawCircle(
          point,
          nodeRadius + 2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = AppColors.primaryStrong,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GraphPainter oldDelegate) =>
      oldDelegate.graph != graph ||
      oldDelegate.positions != positions ||
      oldDelegate.selectedId != selectedId;
}
