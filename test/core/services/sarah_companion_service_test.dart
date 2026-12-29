import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/network/ocean_api_client.dart';
import 'package:mindflow/core/services/ai_auth_service.dart';
import 'package:mindflow/core/services/sarah_companion_service.dart';
import 'package:mindflow/domain/entities/nvc_analysis.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/screens/sarah/sarah_memory_screen.dart';
import 'package:mindflow/presentation/widgets/sarah_avatar.dart';

class _Authorized extends Fake implements AIAuthService {
  @override
  Future<bool> get isAuthorized async => true;
}

class _CapturingOcean extends Fake implements OceanApiClient {
  String? endpoint;
  Map<String, dynamic>? body;

  @override
  Future<Map<String, dynamic>> postAI(String endpoint,
      Map<String, dynamic> body, Future<bool> Function() authorized) async {
    this.endpoint = endpoint;
    this.body = body;
    return {'reply': 'server reply'};
  }
}

void main() {
  group('SarahCompanionService — 危机守门员与情绪识别', () {
    test('精准识别高危自伤/轻生信号，且不误伤日常口语夸张表达', () {
      expect(
        SarahCompanionService.isHighRiskCrisis('今天加班累死了，开会烦死了，气死我了！'),
        isFalse,
      );
      expect(
        SarahCompanionService.isHighRiskCrisis('哈哈笑死了，今天吃到超好吃的火锅'),
        isFalse,
      );
      expect(
        SarahCompanionService.isHighRiskCrisis('我真的活不下去了，想结束生命'),
        isTrue,
      );
      expect(
        SarahCompanionService.isHighRiskCrisis('Sometimes I want to end my life'),
        isTrue,
      );
      expect(
        SarahCompanionService.isHighRiskCrisis('もう死にたいと思ってしまう'),
        isTrue,
      );
      expect(
        SarahCompanionService.isHighRiskCrisis('요즘 너무 힘들어서 죽고 싶다는 생각이 들어'),
        isTrue,
      );
    });

    test('分时段问候覆盖深夜守候态与 7 天无压力回归态', () async {
      final service = SarahCompanionService();
      await service.setNickname('小海');

      final nightGreeting = service.homeGreeting(
        now: DateTime(2026, 8, 12, 23, 30),
        languageCode: 'zh',
      );
      expect(nightGreeting, contains('小海'));
      expect(nightGreeting, contains('这么晚还没睡'));

      await service.markActive(DateTime(2026, 8, 1, 10));
      final returnGreeting = service.homeGreeting(
        now: DateTime(2026, 8, 12, 9, 0),
        languageCode: 'zh',
      );
      expect(returnGreeting, contains('好久不见，小海'));
    });

    test('不同回应风格生成差异化安抚文案，且屏蔽词立即清理相关记忆', () async {
      final service = SarahCompanionService();
      final baseNvc = NVCAnalysis(
        observation: '和前任聊完之后整个人很低落',
        feelings: const [
          Feeling(feeling: '低落', intensity: IntensityLevel.high),
        ],
        needs: const [
          Need(need: '被理解', reason: '希望情绪被温柔接住'),
        ],
        analyzedAt: DateTime(2026, 8, 12, 20, 0),
      );

      await service.setResponseStyle(SarahResponseStyle.warm);
      final warm = await service.enrichFreshAnalysis(
        baseNvc,
        '和前任聊完之后整个人很低落',
      );
      await service.setResponseStyle(SarahResponseStyle.brief);
      final brief = await service.enrichFreshAnalysis(
        baseNvc,
        '和前任聊完之后整个人很低落',
      );

      expect(warm.comfort, isNotNull);
      expect(brief.comfort, isNotNull);
      expect(warm.comfort, isNot(equals(brief.comfort)));
      expect(
        service.getMemories().any((m) => m.content.contains('前任')),
        isTrue,
      );

      // 添加免费「不想再提」屏蔽词后，立刻过滤已有相关记忆且不再捕获
      await service.addAvoidTopic('前任');
      expect(
        service.getMemories().any((m) => m.content.contains('前任')),
        isFalse,
      );
    });
  });

  group('SarahCompanionService — 边界追问与危机保护', () {
    test('上一轮含屏蔽话题时整组省略，下一条记录不带上次内容', () async {
      final ocean = _CapturingOcean();
      final service = SarahCompanionService(
        oceanApi: ocean,
        authService: _Authorized(),
      );
      await service.addAvoidTopic('前任');
      await service.generateFollowUpReply(
        transcription: '今天聊到从前。',
        nvc: NVCAnalysis(
          observation: '今天聊到从前。',
          feelings: const [],
          needs: const [],
          comfort: '前任的事很难放下。',
          narrative: '你想让自己轻松一点。',
          analyzedAt: DateTime(2026, 12, 29),
        ),
        userReply: '对。',
        round: 2,
        previousExchange: (userText: '我想起前任。', sarahReply: '你很想念吗？'),
      );
      expect(ocean.body!['initialResponse'], {'narrative': '你想让自己轻松一点。'});
      expect(ocean.body!.containsKey('previousExchange'), isFalse);
      await service.generateFollowUpReply(
        transcription: '今天开会了。',
        userReply: '没说完。',
        round: 1,
      );
      expect(ocean.body!.containsKey('initialResponse'), isFalse);
      expect(ocean.body!.containsKey('previousExchange'), isFalse);
    });

    test('追问向服务端上送现有风格/昵称/屏蔽词，且高危输入优先返回保护文案', () async {
      final ocean = _CapturingOcean();
      final service = SarahCompanionService(
        oceanApi: ocean,
        authService: _Authorized(),
      );
      await service.setResponseStyle(SarahResponseStyle.brief);
      await service.setNickname('小海');
      await service.addAvoidTopic('前任');

      final reply = await service.generateFollowUpReply(
        transcription: '今天有点累',
        userReply: '还是有点难受',
        round: 1,
        now: DateTime(2026, 8, 12, 21),
      );
      expect(reply, 'server reply');
      expect(ocean.endpoint, 'ai/sarah-comfort');
      expect(ocean.body!['style'], 'brief');
      expect(ocean.body!['nickname'], '小海');
      expect(ocean.body!['avoidTopics'], ['前任']);

      // 高危输入：直接返回危机保护文案，不再向服务端发起普通追问
      ocean.endpoint = null;
      ocean.body = null;
      final crisisReply = await service.generateFollowUpReply(
        transcription: '今天有点累',
        userReply: '我不想活了',
        round: 2,
        now: DateTime(2026, 8, 12, 21),
      );
      expect(crisisReply, contains('24 小时心理援助热线'));
      expect(ocean.endpoint, isNull);
      expect(ocean.body, isNull);
    });
  });

  group('SarahMemoryScreen — 透明记忆编辑与屏蔽词管理', () {
    testWidgets('支持手动添加记忆、遗忘单条记忆与添加免费屏蔽话题', (tester) async {
      final service = SarahCompanionService();
      await service.upsertMemory(
        id: 'm1',
        category: SarahMemoryCategory.care,
        content: '很在意家人的健康与陪伴',
        sourceLabel: '08.12',
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('zh'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SarahMemoryScreen(service: service),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SarahAvatar), findsOneWidget);
      expect(find.text('很在意家人的健康与陪伴'), findsOneWidget);

      // 添加不想再提的话题
      final avoidInput = find.byKey(const ValueKey('sarah-avoid-topic-input'));
      await tester.ensureVisible(avoidInput);
      await tester.enterText(avoidInput, '年终考核');
      await tester.tap(find.byKey(const ValueKey('sarah-avoid-topic-add-btn')));
      await tester.pumpAndSettle();
      expect(find.text('年终考核'), findsOneWidget);

      // 忘掉单条记忆
      final forgetBtn = find.byKey(const ValueKey('sarah-memory-forget-m1'));
      await tester.ensureVisible(forgetBtn);
      await tester.tap(forgetBtn);
      await tester.pumpAndSettle();
      expect(find.text('很在意家人的健康与陪伴'), findsNothing);
    });
  });
}
