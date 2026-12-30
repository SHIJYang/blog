import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/feedback.dart';
import '../../../data/models/persona_models.dart';
import '../../../data/services/ai_persona_service.dart';
import '../../widgets/dawn/dawn_widgets.dart';

/// 选择 AI 人设性格的底部弹层；选中并保存成功后返回最新状态。
Future<AiPersonaState?> showPersonaPickerSheet(BuildContext context) {
  return showModalBottomSheet<AiPersonaState>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.elevated,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => const _PersonaPickerSheet(),
  );
}

class _PersonaPickerSheet extends StatefulWidget {
  const _PersonaPickerSheet();

  @override
  State<_PersonaPickerSheet> createState() => _PersonaPickerSheetState();
}

class _PersonaPickerSheetState extends State<_PersonaPickerSheet> {
  late final AiPersonaService _service;
  AiPersonaState? _state;
  bool _loading = true;
  String? _error;
  String? _savingCode;

  @override
  void initState() {
    super.initState();
    _service = AiPersonaService(context.read<ApiClient>());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = await _service.list();
      if (!mounted) return;
      setState(() {
        _state = state;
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

  Future<void> _select(AiPersonaOption persona) async {
    if (_savingCode != null) return;
    if (persona.code == _state?.activeCode) {
      Navigator.pop(context, _state);
      return;
    }
    setState(() => _savingCode = persona.code);
    try {
      final next = await _service.select(persona.code);
      if (!mounted) return;
      Navigator.pop(context, next);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _savingCode = null);
      showAppMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg + bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DawnSheetHandle(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '选择 AI 性格',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: '关闭',
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '切换后，下一条拾光对话 / 记录就会使用新的性格语气。',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.md),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Text(_error!, style: const TextStyle(color: AppColors.error)),
                    const SizedBox(height: AppSpacing.sm),
                    DawnButton(
                      label: '重试',
                      icon: Icons.refresh,
                      variant: DawnButtonVariant.secondary,
                      size: DawnButtonSize.sm,
                      onPressed: _load,
                    ),
                  ],
                ),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.6,
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _state?.personas.length ?? 0,
                  separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final persona = _state!.personas[index];
                    final active = persona.code == _state?.activeCode;
                    final saving = _savingCode == persona.code;
                    return _PersonaOptionTile(
                      persona: persona,
                      active: active,
                      saving: saving,
                      onTap: () => _select(persona),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PersonaOptionTile extends StatelessWidget {
  const _PersonaOptionTile({
    required this.persona,
    required this.active,
    required this.saving,
    required this.onTap,
  });

  final AiPersonaOption persona;
  final bool active;
  final bool saving;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.card),
      onTap: saving ? null : onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: active
              ? AppColors.navActiveBg
              : AppColors.surface.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          persona.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (active) ...[
                        const SizedBox(width: 8),
                        const MiniTag(text: '当前', color: AppColors.primaryStrong),
                      ],
                    ],
                  ),
                  if (persona.tagline.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      persona.tagline,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryStrong,
                      ),
                    ),
                  ],
                  if (persona.description.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      persona.description,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.55,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (saving)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (active)
              const Icon(Icons.check_circle, color: AppColors.primary, size: 20)
            else
              const Icon(Icons.circle_outlined, color: AppColors.border, size: 20),
          ],
        ),
      ),
    );
  }
}

class MiniTag extends StatelessWidget {
  const MiniTag({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
