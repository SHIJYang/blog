import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/memory_service.dart';
import '../widgets/states.dart';

/// 情绪统计：分布条形图（情绪优先的产品口径，锚点不是事件是心情）。
class EmotionsPage extends StatefulWidget {
  const EmotionsPage({super.key});

  @override
  State<EmotionsPage> createState() => _EmotionsPageState();
}

class _EmotionsPageState extends State<EmotionsPage> {
  late final MemoryService _service;
  List<EmotionStat> _stats = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = MemoryService(context.read<ApiClient>());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stats = await _service.emotionStats();
      if (!mounted) return;
      setState(() {
        _stats = stats;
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
    final total = _stats.fold<int>(0, (sum, s) => sum + s.count);
    return Scaffold(
      appBar: AppBar(title: const Text('情绪')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppLayout.narrow),
          child: _buildBody(total),
        ),
      ),
    );
  }

  Widget _buildBody(int total) {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) return LoadStateView(error: _error, onRetry: _load);
    if (_stats.isEmpty) {
      return const EmptyState(
        message: '还没有情绪记录。',
        hint: '在拾光里记录几次当下心情，这里会按情绪汇总成分布。',
        icon: Icons.mood_outlined,
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (total > 0) ...[
          Text(
            '共 $total 次情绪锚点',
            style: Theme.of(context).textTheme.labelSmall,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        for (final s in _stats)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: _EmotionBar(stat: s, total: total),
          ),
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }
}

class _EmotionBar extends StatelessWidget {
  const _EmotionBar({required this.stat, required this.total});

  final EmotionStat stat;
  final int total;

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : stat.count / total;
    final color = emotionColor(stat.emotion);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              stat.emotion,
              style: const TextStyle(
                fontSize: 15,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '${stat.count} 次 · ${(ratio * 100).toStringAsFixed(0)}%',
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.code),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              minHeight: 6,
              backgroundColor: AppColors.surface,
              valueColor: AlwaysStoppedAnimation(color),
              borderRadius: BorderRadius.circular(AppRadius.code),
            ),
          ),
        ),
      ],
    );
  }
}
