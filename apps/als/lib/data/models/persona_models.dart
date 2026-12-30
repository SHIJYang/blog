import 'json.dart';

/// AI 性格人设选项（GET/PUT /api/ai/persona）。
class AiPersonaOption {
  const AiPersonaOption({
    required this.code,
    required this.name,
    this.tagline = '',
    this.description = '',
  });

  final String code;
  final String name;
  final String tagline;
  final String description;

  static AiPersonaOption fromJson(Map<String, dynamic> j) => AiPersonaOption(
        code: asStr(j['code']) ?? '',
        name: asStr(j['name']) ?? '',
        tagline: asStr(j['tagline']) ?? '',
        description: asStr(j['description']) ?? '',
      );
}

class AiPersonaState {
  const AiPersonaState({
    required this.activeCode,
    required this.defaultCode,
    required this.personas,
  });

  final String activeCode;
  final String defaultCode;
  final List<AiPersonaOption> personas;

  AiPersonaOption? get active {
    for (final persona in personas) {
      if (persona.code == activeCode) return persona;
    }
    return null;
  }

  static AiPersonaState fromJson(Map<String, dynamic> j) => AiPersonaState(
        activeCode: asStr(j['activeCode']) ?? '',
        defaultCode: asStr(j['defaultCode']) ?? '',
        personas: asMapList(j['personas']).map(AiPersonaOption.fromJson).toList(),
      );
}
