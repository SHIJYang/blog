import 'package:als/core/network/api_client.dart';
import 'package:als/core/storage/token_store.dart';
import 'package:als/core/theme/app_theme.dart';
import 'package:als/data/models/almanac_models.dart';
import 'package:als/data/models/idea_models.dart';
import 'package:als/data/models/memory_models.dart';
import 'package:als/presentation/niansheng/widgets/idea_card.dart';
import 'package:als/presentation/shiguang/shiguang_home_page.dart';
import 'package:als/presentation/shiguang/widgets/almanac_card.dart';
import 'package:als/presentation/shiguang/widgets/memory_card.dart';
import 'package:als/presentation/shiguang/widgets/phase_card.dart';
import 'package:als/presentation/widgets/dawn/dawn_widgets.dart';
import 'package:als/presentation/widgets/uiverse/uiverse_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _almanacDay = AlmanacDay(
  year: '2026',
  month: '10',
  day: '01',
  weekday: '星期三',
  lunarMonth: '八月',
  lunarDay: '初十',
  ganZhiYear: '丙午年',
  ganZhiMonth: '戊戌月',
  ganZhiDay: '己卯日',
  yi: ['祭祀', '祈福', '会友'],
  ji: ['动土', '开仓'],
  festivals: ['国庆节'],
  zodiac: '马',
  constellation: '天秤座',
  dayWuXing: '城墙土',
  xiu: '室宿',
  liuYao: '赤口',
  jieQi: '寒露',
  jieQiMessage: '',
  chongSha: '冲鸡煞西',
);

const _phase = PhaseState(
  days: 30,
  statement: '最近的日子安静而松弛，记得最多的是傍晚。',
  source: 'ai',
  segments: [
    PhaseSegment(start: '11-08', end: '11-14', memoryCount: 0, emotions: [], titles: []),
    PhaseSegment(start: '11-15', end: '11-21', memoryCount: 2, emotions: [], titles: []),
    PhaseSegment(start: '11-22', end: '11-28', memoryCount: 4, emotions: [], titles: []),
    PhaseSegment(start: '11-29', end: '12-05', memoryCount: 1, emotions: [], titles: []),
  ],
);

Widget _scaledApp(Widget child) {
  return MaterialApp(
    theme: AppTheme.light,
    builder: (context, appChild) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
      child: appChild!,
    ),
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('320dp 窄屏 + 1.3 倍字号：核心卡片不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_scaledApp(
      const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AlmanacCard(
            loading: false,
            day: _almanacDay,
            stat: MemoryStat(continueDays: 7, totalMemory: 42, chattingCount: 3),
            sealedCount: 2,
          ),
          SizedBox(height: 16),
          MemoryCard(
            item: MemoryListItem(
              id: 1,
              autoTitle: '海边的一个下午',
              diaryPreview: '风很大，但我们聊得很慢，浪打上来的时候谁都没有说话。',
              status: 3,
              privacy: 1,
              kind: 2,
              emotions: '松弛,治愈',
              messageCount: 6,
            ),
          ),
          SizedBox(height: 16),
          PhaseCard(phase: _phase),
          SizedBox(height: 16),
          IdeaCard(
            idea: Idea(
              id: 1,
              content: '把拾光做成习惯，每天写一句，然后慢慢看见自己的变化。',
              state: 'seed',
              stateName: '种子',
              isTerminal: false,
              priority: 2,
              tags: '拾光,习惯,长期',
              source: 1,
              allowedTargets: [],
            ),
          ),
        ],
      ),
    ));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('输入框光标垂直居中，聚焦时占位文案仍可见', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final state = ShiguangState(ApiClient(TokenStore()));
    final controller = TextEditingController();
    addTearDown(() {
      controller.dispose();
      state.dispose();
    });

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              FragmentComposer(state: state),
              const SizedBox(height: 24),
              DawnPromptComposer(
                controller: controller,
                placeholder: '说点什么…',
                showAttach: true,
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    for (var i = 0; i < 2; i++) {
      final fieldRect = tester.getRect(find.byType(TextField).at(i));
      final editableRect = tester.getRect(find.byType(EditableText).at(i));
      expect(
        (editableRect.center.dy - fieldRect.center.dy).abs(),
        lessThan(0.5),
        reason: '第 $i 个输入框光标应垂直居中',
      );
    }

    await tester.tap(find.byType(TextField).at(1));
    await tester.pumpAndSettle();
    expect(find.text('说点什么…'), findsOneWidget);
    final focusedField = tester.getRect(find.byType(TextField).at(1));
    final focusedEditable = tester.getRect(find.byType(EditableText).at(1));
    expect((focusedEditable.center.dy - focusedField.center.dy).abs(), lessThan(0.5));
  });

  testWidgets('文字 CTA 与退出按钮具备语义标签及 44dp 触控高度', (tester) async {
    final semantics = tester.ensureSemantics();
    var ctaTaps = 0;
    var logoutTaps = 0;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Column(
          children: [
            UiverseCtaButton(label: '注册账号', onPressed: () => ctaTaps++),
            UiverseLogoutButton(onPressed: () => logoutTaps++),
          ],
        ),
      ),
    ));

    expect(find.bySemanticsLabel('注册账号'), findsOneWidget);
    expect(find.bySemanticsLabel('退出登录'), findsOneWidget);
    expect(tester.getSize(find.byType(UiverseCtaButton)).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(find.byType(UiverseLogoutButton)).height, greaterThanOrEqualTo(44));

    await tester.tap(find.byType(UiverseCtaButton));
    await tester.tap(find.byType(UiverseLogoutButton));
    expect(ctaTaps, 1);
    expect(logoutTaps, 1);
    semantics.dispose();
  });
}
