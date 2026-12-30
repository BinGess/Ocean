import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/services/home_backdrop_service.dart';
import 'package:mindflow/core/services/pro_subscription_service.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/presentation/screens/home/home_backdrop_picker_sheet.dart';
import 'package:mindflow/presentation/screens/home/lake_backdrop.dart';

void main() {
  group('HomeBackdropService', () {
    test('free users get lake, warmPaper, and fixed mode; rest require Pro',
        () async {
      final service = HomeBackdropService(proService: _FakeProService(false));

      expect(HomeBackdropTheme.values.length, 10);
      expect(service.isThemeUnlocked(HomeBackdropTheme.lake), isTrue);
      expect(service.isThemeUnlocked(HomeBackdropTheme.warmPaper), isTrue);
      for (final theme in HomeBackdropTheme.values.skip(2)) {
        expect(service.isThemeUnlocked(theme), isFalse, reason: theme.id);
      }

      expect(service.isModeUnlocked(HomeBackdropMode.fixed), isTrue);
      expect(service.isModeUnlocked(HomeBackdropMode.daily), isFalse);
      expect(service.isModeUnlocked(HomeBackdropMode.timeOfDay), isFalse);

      expect(await service.selectTheme(HomeBackdropTheme.warmPaper), isTrue);
      expect(service.resolveTheme(), HomeBackdropTheme.warmPaper);

      expect(
          await service.selectTheme(HomeBackdropTheme.cherryBreeze), isFalse);
      expect(await service.selectMode(HomeBackdropMode.daily), isFalse);
      expect(await service.selectMode(HomeBackdropMode.timeOfDay), isFalse);

      // New badge shows once after upgrade and disappears once tapped.
      expect(service.showNewBadge, isTrue);
      await service.markPickerSeen();
      expect(service.showNewBadge, isFalse);

      // Live preview works even for locked Pro themes and clears cleanly.
      service.setPreviewTheme(HomeBackdropTheme.snowyCabin);
      expect(service.resolveTheme(), HomeBackdropTheme.snowyCabin);
      service.setPreviewTheme(null);
      expect(service.resolveTheme(), HomeBackdropTheme.warmPaper);
      service.dispose();
    });

    test('Pro users unlock all 10 scenes, daily rotation, and time-of-day mode',
        () async {
      final service = HomeBackdropService(proService: _FakeProService(true));

      for (final theme in HomeBackdropTheme.values) {
        expect(service.isThemeUnlocked(theme), isTrue, reason: theme.id);
      }
      for (final mode in HomeBackdropMode.values) {
        expect(service.isModeUnlocked(mode), isTrue, reason: mode.id);
      }

      // Daily rotation cycles deterministically across all 10 themes.
      expect(await service.selectMode(HomeBackdropMode.daily), isTrue);
      final day1 = service.resolveTheme(now: DateTime(2026, 6, 1));
      final day2 = service.resolveTheme(now: DateTime(2026, 6, 2));
      expect(day1, isNot(equals(day2)));

      // Day & Night mode flows through morning/day/afternoon/dusk/night scenes.
      expect(await service.selectMode(HomeBackdropMode.timeOfDay), isTrue);
      expect(
        service.resolveTheme(now: DateTime(2026, 6, 1, 8)),
        HomeBackdropTheme.morningMeadow,
      );
      expect(
        service.resolveTheme(now: DateTime(2026, 6, 1, 13)),
        HomeBackdropTheme.lake,
      );
      expect(
        service.resolveTheme(now: DateTime(2026, 6, 1, 16)),
        HomeBackdropTheme.wheatField,
      );
      expect(
        service.resolveTheme(now: DateTime(2026, 6, 1, 19)),
        HomeBackdropTheme.sunsetLighthouse,
      );
      expect(
        service.resolveTheme(now: DateTime(2026, 6, 1, 21)),
        HomeBackdropTheme.snowyCabin,
      );
      expect(
        service.resolveTheme(now: DateTime(2026, 6, 1, 23)),
        HomeBackdropTheme.moonlitLake,
      );
      service.dispose();
    });
  });

  testWidgets('all 10 LakeBackdrop scenes paint without errors', (tester) async {
    for (final theme in HomeBackdropTheme.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 320,
              height: 600,
              child: LakeBackdrop(theme: theme),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull, reason: theme.id);
    }
  });

  testWidgets(
      'HomeBackdropPickerSheet switches free scene and gates Pro scenes & modes',
      (tester) async {
    final service = HomeBackdropService(proService: _FakeProService(false));
    addTearDown(service.dispose);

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
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  HomeBackdropPickerSheet.show(context, service: service),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Switch to free warmPaper scene.
    await tester.tap(find.text('暖纸晨光'));
    await tester.pumpAndSettle();
    expect(service.selectedTheme, HomeBackdropTheme.warmPaper);

    // Tapping locked daily mode shows Pro CTA naming 「每日一景」.
    await tester.tap(find.text('每日一景'));
    await tester.pumpAndSettle();
    expect(find.textContaining('每日一景'), findsWidgets);
    expect(find.textContaining('升级 Pro'), findsOneWidget);

    // Tapping locked Pro scene live-previews it and shows Pro CTA.
    await tester.tap(find.text('樱风庭院'));
    await tester.pumpAndSettle();
    expect(service.previewTheme, HomeBackdropTheme.cherryBreeze);
    expect(find.textContaining('樱风庭院'), findsWidgets);

    // Closing clears transient preview and restores free selection.
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(service.previewTheme, isNull);
    expect(service.resolveTheme(), HomeBackdropTheme.warmPaper);
  });
}

class _FakeProService extends Fake implements ProSubscriptionService {
  _FakeProService(this._pro);
  final bool _pro;

  @override
  bool get hasProFeatureAccess => _pro;

  @override
  Stream<bool> get statusStream => const Stream<bool>.empty();
}
