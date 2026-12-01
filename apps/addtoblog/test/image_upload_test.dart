import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:addtoblog/data/services/api_client.dart';
import 'package:addtoblog/data/services/image_api_service.dart';

void main() {
  late HttpServer server;
  late Uri lastUri;
  late String lastBody;
  late Map<String, dynamic> Function() responder;

  setUp(() async {
    responder = () => {
      'code': 200,
      'message': '操作成功',
      'data': {
        'url': 'https://cdn.imgos.cn/vip/11057/cover.png',
        'thumbnail_url': 'https://cdn.imgos.cn/vip/11057/cover_thumb.png',
      },
    };
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      lastUri = request.uri;
      lastBody = await utf8.decoder.bind(request).join();
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(responder()));
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  ImageApiService buildService() =>
      ImageApiService(ApiClient(baseUrl: 'http://127.0.0.1:${server.port}'));

  test('走 /api/upload/image?isPrivate=0，字段名 file，取 data.url', () async {
    final result = await buildService().upload(
      Uint8List.fromList(utf8.encode('fake-image-bytes')),
      'cover.png',
    );

    expect(result.isSuccess, isTrue);
    expect(result.data, 'https://cdn.imgos.cn/vip/11057/cover.png');

    expect(lastUri.path, '/api/upload/image');
    expect(lastUri.queryParameters['isPrivate'], '0');
    expect(lastBody, contains('name="file"'));
    expect(lastBody, contains('filename="cover.png"'));
    expect(lastBody, contains('image/png'));
  });

  test('data 里没有 url 时按失败处理', () async {
    responder = () => {
      'code': 200,
      'message': '操作成功',
      'data': <String, dynamic>{},
    };

    final result = await buildService().upload(
      Uint8List.fromList(utf8.encode('x')),
      'cover.png',
    );

    expect(result.isSuccess, isFalse);
    expect(result.message, contains('未返回图片地址'));
  });

  test('业务错误码原样透出后端 message', () async {
    responder = () => {'code': 500, 'message': '图片格式不支持', 'data': null};

    final result = await buildService().upload(
      Uint8List.fromList(utf8.encode('x')),
      'cover.png',
    );

    expect(result.isSuccess, isFalse);
    expect(result.message, '图片格式不支持');
  });
}
