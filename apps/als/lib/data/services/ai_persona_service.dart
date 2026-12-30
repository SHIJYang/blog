import '../../core/network/api_client.dart';
import '../models/persona_models.dart';

/// AI 人设性格选择（/api/ai/persona）。
class AiPersonaService {
  AiPersonaService(this._client);

  final ApiClient _client;

  Future<AiPersonaState> list() async {
    final data = await _client.get('/api/ai/persona');
    return AiPersonaState.fromJson((data as Map<String, dynamic>?) ?? const {});
  }

  Future<AiPersonaState> select(String code) async {
    final data = await _client.put('/api/ai/persona', body: {'code': code});
    return AiPersonaState.fromJson((data as Map<String, dynamic>?) ?? const {});
  }
}
