import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/memory_service.dart';
import '../../state/auth_state.dart';
import '../../state/pin_state.dart';
import 'memory_detail_page.dart';
import 'widgets/memory_card.dart';
import 'widgets/pin_gate.dart';
import '../widgets/states.dart';
import 'package:provider/provider.dart';

/// 那年今日：跨年份按月-日回看（finish_time）。
class OnThisDayPage extends StatefulWidget {
  const OnThisDayPage({super.key});

  @override
  State<OnThisDayPage> createState() => _OnThisDayPageState();
}

class _OnThisDayPageState extends State<OnThisDayPage> {
  late final MemoryService _service;
  DateTime _date = DateTime.now();
  List<MemoryListItem> _items = [];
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
      final pin = context.read<PinState>();
      final sealed = (pin.status?.unlocked ?? false) || (pin.sealedToken?.isNotEmpty ?? false);
      final items = await _service.onThisDay(date: _date, sealed: sealed);
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null && picked != _date) {
      _date = picked;
      _load();
    }
  }

  Future<void> _open(MemoryListItem item) async {
    if (item.privacy == 2) {
      final ok = await ensureSealUnlocked(context);
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MemoryDetailPage(memoryId: item.id)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('那年今日')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppLayout.wide),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  0,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_outlined, size: 18),
                    label: Text(formatDate(_date)),
                  ),
                ),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) return LoadStateView(error: _error, onRetry: _load);
    if (_items.isEmpty) {
      return EmptyState(
        message: '这一天没有记录。',
        hint: '换一个日期看看，或回到拾光记下今天，明年今日会在这里重逢。',
        icon: Icons.event_available_outlined,
        action: OutlinedButton.icon(
          onPressed: _pickDate,
          icon: const Icon(Icons.event_outlined, size: 18),
          label: const Text('换一天'),
        ),
      );
    }
    final token = context.read<AuthState>().token;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      itemCount: _items.length,
      itemBuilder: (context, i) => MemoryCard(
        item: _items[i],
        token: token,
        onTap: () => _open(_items[i]),
      ),
    );
  }
}
