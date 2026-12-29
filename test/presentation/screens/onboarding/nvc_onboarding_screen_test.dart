import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:mindflow/core/di/injection.dart';
import 'package:mindflow/core/services/sarah_companion_service.dart';
import 'package:mindflow/data/datasources/local/hive_database.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/screens/onboarding/nvc_onboarding_screen.dart';
import 'package:mindflow/presentation/widgets/sarah_avatar.dart';

class _FakeSettingsBox extends Fake implements Box<dynamic> {
  final Map<String, dynamic> _store = {};

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) {
    return _store.containsKey(key) ? _store[key] : defaultValue;
  }

  @override
  Future<void> put(dynamic key, dynamic value) async {
    _store[key as String] = value;
  }

  @override
  Future<void> delete(dynamic key) async {
    _store.remove(key as String);
  }
}

class _FakeHiveDatabase extends Fake implements HiveDatabase {
  final _FakeSettingsBox _settingsBox = _FakeSettingsBox();

  @override
  Box<dynamic> get settingsBox => _settingsBox;
}

Widget _buildTestable({
  required VoidCallback onComplete,
  int initialStep = 0,
}) {
  return MaterialApp(
    locale: const Locale('zh'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: NVCOnboardingScreen(
      onComplete: onComplete,
      initialStep: initialStep,
    ),
  );
}

void main() {
  late _FakeHiveDatabase fakeDb;
  late SarahCompanionService sarahService;

  setUp(() {
    fakeDb = _FakeHiveDatabase();
    if (getIt.isRegistered<HiveDatabase>()) {
      getIt.unregister<HiveDatabase>();
    }
    if (getIt.isRegistered<SarahCompanionService>()) {
      getIt.unregister<SarahCompanionService>();
    }
    getIt.registerSingleton<HiveDatabase>(fakeDb);
    sarahService = SarahCompanionService(database: fakeDb);
    getIt.registerSingleton<SarahCompanionService>(sarahService);
  });

  tearDown(() {
    if (getIt.isRegistered<SarahCompanionService>()) {
      getIt.unregister<SarahCompanionService>();
    }
    if (getIt.isRegistered<HiveDatabase>()) {
      getIt.unregister<HiveDatabase>();
    }
  });

  group('NVCOnboardingScreen (Sarah 2.0 三步首次见面)', () {
    testWidgets('Step 1 展示 Sarah 初次问候、单屏唯一插画、昵称输入与跳过按钮',
        (tester) async {
      await tester.pumpWidget(_buildTestable(onComplete: () {}));
      await tester.pump();

      expect(find.text('你好呀，我是 Sarah'), findsOneWidget);
      expect(find.text('跳过'), findsOneWidget);
      expect(find.byType(SarahAvatar), findsOneWidget);
      expect(
        find.byKey(const ValueKey('sarah-onboard-nickname-input')),
        findsOneWidget,
      );
    });

    testWidgets('可输入昵称、选择回应风格并直接开始，同时持久化设置',
        (tester) async {
      int callCount = 0;
      await tester.pumpWidget(_buildTestable(onComplete: () => callCount++));
      await tester.pump();

      await tester.enterText(
        find.byKey(const ValueKey('sarah-onboard-nickname-input')),
        '阿斌',
      );
      await tester.tap(
        find.byKey(const ValueKey('sarah-onboard-primary-cta-step-0')),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('你希望我平时怎么回应你？'), findsOneWidget);
      expect(find.text('温柔安抚'), findsOneWidget);
      expect(find.text('理性梳理'), findsOneWidget);
      expect(find.text('简短陪伴'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('sarah-style-option-rational')),
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const ValueKey('sarah-onboard-primary-cta-step-1')),
      );
      await tester.pump();
      await tester.pump();

      expect(callCount, 1);
      expect(sarahService.displayNickname(), '阿斌');
      expect(sarahService.responseStyle, SarahResponseStyle.rational);
      expect(
        fakeDb.settingsBox.get('onboarding_completed', defaultValue: false),
        isTrue,
      );
    });

    testWidgets('Step 3 可选示例预览保留打字机效果与可展开四项拆解', (tester) async {
      int callCount = 0;
      await tester.pumpWidget(
        _buildTestable(onComplete: () => callCount++, initialStep: 2),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));

      expect(find.text('今天开会被打断，很烦。', findRichText: true), findsOneWidget);
      expect(find.text('Sarah 的第一句安抚'), findsOneWidget);
      expect(find.byType(SarahAvatar), findsOneWidget);

      final toggle = find.byKey(const ValueKey('sarah-onboard-demo-toggle-nvc'));
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(find.text('事实观察'), findsOneWidget);
      expect(find.text('我现在的感受'), findsOneWidget);
      expect(find.text('我需要'), findsOneWidget);
      expect(find.text('行动 Tips'), findsOneWidget);

      await tester.ensureVisible(find.text('现在换你来试试'));
      await tester.pump();
      await tester.tap(find.text('现在换你来试试'));
      await tester.pump();
      await tester.pump();
      expect(callCount, 1);
    });

    testWidgets('点击「跳过」只触发一次 onComplete 并写入 onboarding_completed',
        (tester) async {
      int callCount = 0;
      await tester.pumpWidget(_buildTestable(onComplete: () => callCount++));
      await tester.pump();

      await tester.tap(find.text('跳过'));
      await tester.pump();
      await tester.tap(find.text('跳过'));
      await tester.pump();

      expect(callCount, 1);
      expect(
        fakeDb.settingsBox.get('onboarding_completed', defaultValue: false),
        isTrue,
      );
    });
  });
}
