import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:als/core/network/api_exception.dart';
import 'package:als/core/theme/app_theme.dart';
import 'package:als/data/models/almanac_models.dart';
import 'package:als/data/models/memory_models.dart';
import 'package:als/data/services/almanac_service.dart';
import 'package:als/presentation/shiguang/widgets/almanac_card.dart';

/// 接口盒 getday 的真实返回样例（来自接口文档）。
const _sampleJson = <String, dynamic>{
  'code': 200,
  'ynian': '2025',
  'yyue': '10',
  'yri': '1',
  'nyue': '八月',
  'nri': '初十',
  'ganzhinian': '乙巳年',
  'ganzhiyue': '乙酉月',
  'ganzhiri': '癸卯日',
  'yinzheng': null,
  'xingqi': '星期三',
  'yi': '破屋|坏垣|求医|治病|余事勿取',
  'ji': '移徙|入宅',
  'jieri': '国庆节|世界音乐日|国际老人节',
  'shengxiao': '蛇',
  'xingzuo': '天秤座',
  'xiangchong': '冲鸡 （丁酉）煞西',
  'jijie': '秋季',
  'nianwuxing': '覆灯火',
  'yuewuxing': '泉中水',
  'riwuxing': '金箔金',
  'xingxiu': '虚宿（虚日鼠）',
  'liuyao': '大安',
  'shiershen': '破执位',
  'rulueri': '2460955.5',
  'yisilan': '1447年04月09日',
  'pengzu': '癸不词讼理弱敌强，卯不穿井水泉不香。',
  'taishen': '房床门房内南',
  'jieqi': '秋分',
  'jieqimsg': '秋分 第9天 （距下一个节气“寒露”，还有7天）',
};

const _stat = MemoryStat(
  continueDays: 7,
  totalMemory: 42,
  chattingCount: 3,
);

http.Response _jsonResponse(Object body, {int status = 200}) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AlmanacDay', () {
    test('完整字段解析：农历、干支、宜忌、节日、节气', () {
      final day = AlmanacDay.fromJson(_sampleJson);

      expect(day.year, '2025');
      expect(day.month, '10');
      expect(day.day, '1');
      expect(day.lunarMonth, '八月');
      expect(day.lunarDay, '初十');
      expect(day.ganZhiYear, '乙巳年');
      expect(day.ganZhiMonth, '乙酉月');
      expect(day.ganZhiDay, '癸卯日');
      expect(day.weekday, '星期三');
      expect(day.yi, hasLength(5));
      expect(day.yi.first, '破屋');
      expect(day.ji, ['移徙', '入宅']);
      expect(day.festivals, ['国庆节', '世界音乐日', '国际老人节']);
      expect(day.zodiac, '蛇');
      expect(day.constellation, '天秤座');
      expect(day.dayWuXing, '金箔金');
      expect(day.xiu, '虚宿（虚日鼠）');
      expect(day.liuYao, '大安');
      expect(day.jieQi, '秋分');
      expect(day.jieQiMessage, contains('寒露'));
    });

    test('缺失或 null 字段归一化为空串与空列表', () {
      final day = AlmanacDay.fromJson(const {'code': 200, 'nyue': null});

      expect(day.lunarMonth, '');
      expect(day.lunarDay, '');
      expect(day.yi, isEmpty);
      expect(day.ji, isEmpty);
      expect(day.festivals, isEmpty);
      expect(day.jieQi, '');
    });

    test('WEEKJ 与无后缀干支会归一化成「周二」「丙午年」', () {
      final day = AlmanacDay.fromJson(const {
        'code': 200,
        'WEEKJ': '2',
        'xingqi': '二',
        'ganzhinian': '丙午',
        'ganzhiyue': '己亥',
        'ganzhiri': '己酉',
        'nyue': '十月',
        'nri': '廿三',
      });

      expect(day.weekday, '周二');
      expect(day.ganZhiYear, '丙午年');
      expect(day.ganZhiMonth, '己亥月');
      expect(day.ganZhiDay, '己酉日');
    });

    test('无 WEEKJ 时按 xingqi 补「周」前缀', () {
      final day = AlmanacDay.fromJson(const {'code': 200, 'xingqi': '三'});

      expect(day.weekday, '周三');
    });
  });

  group('AlmanacService', () {
    test('首次请求成功并写入当日缓存', () async {
      var requests = 0;
      final service = AlmanacService(
        client: MockClient((request) async {
          requests++;
          expect(request.url.queryParameters['id'], isNotEmpty);
          expect(request.url.queryParameters['key'], isNotEmpty);
          return _jsonResponse(_sampleJson);
        }),
      );

      final day = await service.today();

      expect(day.lunarDay, '初十');
      expect(requests, 1);
      service.dispose();
    });

    test('同一天再次读取命中缓存，不重复请求', () async {
      var requests = 0;
      final service = AlmanacService(
        client: MockClient((request) async {
          requests++;
          return _jsonResponse(_sampleJson);
        }),
      );

      await service.today();
      await service.today();

      expect(requests, 1);
      service.dispose();
    });

    test('refresh 忽略缓存重新请求', () async {
      var requests = 0;
      final service = AlmanacService(
        client: MockClient((request) async {
          requests++;
          return _jsonResponse(_sampleJson);
        }),
      );

      await service.today();
      await service.refresh();

      expect(requests, 2);
      service.dispose();
    });

    test('接口返回非 200 业务码时抛 ApiException', () async {
      final service = AlmanacService(
        client: MockClient((request) async => _jsonResponse({
              'code': 400,
              'msg': '通讯秘钥错误。',
            })),
      );

      await expectLater(
        service.today(),
        throwsA(isA<ApiException>()),
      );
      service.dispose();
    });
  });

  group('AlmanacCard', () {
    Widget wrap(Widget child) => MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        );

    testWidgets('有数据时展示农历、宜忌、节日与统计', (tester) async {
      await tester.pumpWidget(wrap(AlmanacCard(
        loading: false,
        day: AlmanacDay.fromJson(_sampleJson),
        stat: _stat,
        sealedCount: 2,
      )));

      expect(find.text('今日历'), findsOneWidget);
      expect(find.text('2025.10.01 · 星期三'), findsOneWidget);
      expect(find.text('八月初十'), findsOneWidget);
      expect(find.text('乙巳年 · 乙酉月 · 癸卯日'), findsOneWidget);
      expect(find.text('国庆节'), findsOneWidget);
      expect(find.text('破屋 · 坏垣 · 求医 · 治病 · 余事勿取'), findsOneWidget);
      expect(find.text('移徙 · 入宅'), findsOneWidget);
      expect(find.textContaining('连续 7 天'), findsOneWidget);
      expect(find.textContaining('2 条已封存'), findsOneWidget);
      expect(find.textContaining('节气 · 秋分'), findsOneWidget);
    });

    testWidgets('加载中展示骨架，不展示数据', (tester) async {
      await tester.pumpWidget(wrap(const AlmanacCard(loading: true)));

      expect(find.text('今日历'), findsNothing);
    });

    testWidgets('失败时展示提示并可点重试', (tester) async {
      var retried = 0;
      await tester.pumpWidget(wrap(AlmanacCard(
        loading: false,
        error: '万年历服务繁忙，请稍后再试',
        onRetry: () => retried++,
      )));

      expect(find.text('农历信息暂时未取到'), findsOneWidget);
      expect(find.text('万年历服务繁忙，请稍后再试'), findsOneWidget);

      await tester.tap(find.text('重试'));
      expect(retried, 1);
    });
  });
}
