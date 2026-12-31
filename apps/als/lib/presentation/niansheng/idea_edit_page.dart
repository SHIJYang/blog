import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/feedback.dart';
import '../../data/models/idea_models.dart';
import '../../data/services/idea_service.dart';

/// 新建 / 编辑想法（内容 + 标签 + 优先级 0~9）。
class IdeaEditPage extends StatefulWidget {
  const IdeaEditPage({super.key, required this.service, this.idea});

  final IdeaService service;

  /// 传了就是编辑。
  final Idea? idea;

  @override
  State<IdeaEditPage> createState() => _IdeaEditPageState();
}

class _IdeaEditPageState extends State<IdeaEditPage> {
  late final TextEditingController _content;
  late final TextEditingController _tags;
  late int _priority;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _content = TextEditingController(text: widget.idea?.content ?? '');
    _tags = TextEditingController(text: widget.idea?.tagList.join(', ') ?? '');
    _priority = widget.idea?.priority ?? 0;
  }

  @override
  void dispose() {
    _content.dispose();
    _tags.dispose();
    super.dispose();
  }

  bool get _editing => widget.idea != null;

  Future<void> _save() async {
    final content = _content.text.trim();
    if (content.isEmpty) {
      showAppMessage(context, '想法内容不能为空');
      return;
    }
    if (content.length > 4000) {
      showAppMessage(context, '想法最多 4000 字');
      return;
    }
    setState(() => _saving = true);
    try {
      final tags = _tags.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      if (_editing) {
        await widget.service.update(widget.idea!.id, content: content, tags: tags, priority: _priority);
      } else {
        await widget.service.create(content: content, tags: tags, priority: _priority);
      }
      if (mounted) {
        showAppMessage(context, _editing ? '已保存' : '已种下，当前在「种子」');
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) showAppMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? '编辑想法' : '种一个想法')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppLayout.narrow),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              TextField(
                controller: _content,
                minLines: 6,
                maxLines: 14,
                autofocus: !_editing,
                maxLength: 4000,
                decoration: const InputDecoration(labelText: '想法内容'),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _tags,
                decoration: const InputDecoration(labelText: '标签（逗号分隔）'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  const Text('优先级'),
                  Expanded(
                    child: Slider(
                      value: _priority.toDouble(),
                      max: 9,
                      divisions: 9,
                      label: 'P$_priority',
                      activeColor: AppColors.primary,
                      onChanged: (v) => setState(() => _priority = v.round()),
                    ),
                  ),
                  Text('P$_priority', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onPrimaryButton,
                        ),
                      )
                    : Text(_editing ? '保存' : '种下'),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
          ),
        ),
      ),
    );
  }
}
