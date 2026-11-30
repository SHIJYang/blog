import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/labels.dart';
import '../../data/models/memory_models.dart';
import '../../data/services/memory_service.dart';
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
      final items = await _service.onThisDay(date: _date);
      setState(() {
        _items = items;
        _loading = false;
      });
    } on ApiException catch (e) {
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
      helpText: '选一个日子，看看那些年的今天',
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
      appBar: AppBar(
        title: const Text('那年今日'),
        actions: [
          TextButton.icon(
            onPressed: _pickDate,
            icon: const Icon(Icons.event_outlined, size: 18),
            label: Text(formatDate(_date)),
          ),
          const SizedBox(width: AppSpacing.sm),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: _buildBody(),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const LoadStateView(loading: true);
    if (_error != null) return LoadStateView(error: _error, onRetry: _load);
    if (_items.isEmpty) {
      return const EmptyState(message: '那些年的今天，风平浪静。', icon: Icons.event_available_outlined);
    }
    return ListView.builder(
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: _items.length,
      itemBuilder: (context, i) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: MemoryCard(item: _items[i], onTap: () => _open(_items[i])),
      ),
    );
  }
}
