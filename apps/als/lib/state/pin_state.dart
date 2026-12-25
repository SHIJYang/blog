import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/storage/token_store.dart';
import '../data/models/memory_models.dart';
import '../data/services/memory_service.dart';
import '../core/network/api_exception.dart';

/// 封存 PIN / 解锁令牌状态。
///
/// - 令牌 5 分钟滑动过期（服务端续期），客户端持久化保存，`unlocked` 以 /pin/status 为准；
/// - 改 PIN 会吊销旧令牌 → [setPin] 后立即清本地；
/// - 连错 5 次锁 30 分钟（业务 423），锁定信息在 [status] 里。
class PinState extends ChangeNotifier {
  PinState(this._api, this._store);

  final ApiClient _api;
  final TokenStore _store;

  PinStatus? status;
  String? sealedToken;
  bool loading = false;

  MemoryService _service() => MemoryService(_api);

  /// 刷新 PIN 状态。
  ///
  /// `/pin/status` 的 `unlocked` 取决于「当前请求」是否带有效解锁令牌，
  /// 所以本地有令牌就必须带上（服务端同时滑动续期）。
  Future<void> refresh() async {
    loading = true;
    notifyListeners();
    try {
      sealedToken = await _store.readSealedToken();
      final data = await _api.get('/api/memory/pin/status', sealed: true);
      status = PinStatus.fromJson(data as Map<String, dynamic>);
    } on ApiException {
      // 令牌失效等：按未解锁处理，不清 hasPin
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// 校验 PIN 并保存解锁令牌（随后 refresh 带令牌确认 unlocked 并续期）。
  Future<void> verify(String pin) async {
    final seal = await _service().pinVerify(pin);
    sealedToken = seal.token;
    await _store.saveSealedToken(seal.token);
    await refresh();
  }

  /// 设置/修改 PIN（4~6 位数字）。旧令牌被服务端吊销，本地立即清理。
  Future<void> setPin(String pin) async {
    await _service().pinSet(pin);
    await lock();
  }

  /// 清理解锁令牌（登出 / 改 PIN / 主动上锁）。
  Future<void> lock() async {
    sealedToken = null;
    await _store.clearSealedToken();
    await refresh();
  }

  void clearLocal() {
    status = null;
    sealedToken = null;
    _store.clearSealedToken();
    notifyListeners();
  }
}
