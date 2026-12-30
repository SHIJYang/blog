import 'dart:convert';

import 'package:als/core/network/api_client.dart';
import 'package:als/core/network/api_exception.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/data/services/memory_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 拾光对话 SSE：解析 delta / tool / done 与错误事件。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('chatSendStream 解析 delta / tool / done 事件', () async {
    var requestBody = <String, dynamic>{};
    final mock = MockClient((request) async {
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      const sse = 'event: meta\n'
          'data: {"memoryId":5}\n\n'
          'event: tool\n'
          'data: {"name":"search_memories","ok":true}\n\n'
          'event: delta\n'
          'data: {"text":"月亮"}\n\n'
          'event: delta\n'
          'data: {"text":"很圆"}\n\n'
          'event: done\n'
          'data: {"reply":"月亮很圆","status":2,"recalled":true,'
          '"relatedMemories":[],"toolsUsed":["search_memories"]}\n\n';
      return http.Response(
        sse,
        200,
        headers: {'content-type': 'text/event-stream; charset=utf-8'},
      );
    });
    final service = MemoryService(ApiClient(TokenStore(), client: mock));
    final deltas = <String>[];
    final tools = <String>[];

    final reply = await service.chatSendStream(
      5,
      '看看月亮',
      onDelta: deltas.add,
      onTool: (name, ok) {
        if (ok) tools.add(name);
      },
    );

    expect(requestBody['stream'], true);
    expect(requestBody['memoryId'], 5);
    expect(requestBody['content'], '看看月亮');
    expect(deltas, ['月亮', '很圆']);
    expect(tools, ['search_memories']);
    expect(reply.reply, '月亮很圆');
    expect(reply.toolsUsed, ['search_memories']);
  });

  test('chatSendStream 解析 error 事件为 ApiException', () async {
    final mock = MockClient((request) async {
      const sse = 'event: error\n'
          'data: {"code":403,"message":"拾光陪伴对话已在后台停用"}\n\n';
      return http.Response(
        sse,
        200,
        headers: {'content-type': 'text/event-stream; charset=utf-8'},
      );
    });
    final service = MemoryService(ApiClient(TokenStore(), client: mock));

    await expectLater(
      service.chatSendStream(5, '你好'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 403)
            .having((e) => e.message, 'message', contains('停用')),
      ),
    );
  });
}
