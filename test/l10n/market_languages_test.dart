import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/core/services/export_formatter.dart';
import 'package:mindflow/domain/entities/quote.dart';
import 'package:mindflow/domain/entities/record.dart';
import 'package:mindflow/l10n/app_localizations.dart';
import 'package:mindflow/l10n/journal_copy.dart';
import 'package:mindflow/l10n/supported_languages.dart';
import 'package:mindflow/presentation/screens/onboarding/nvc_onboarding_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final zh = AppLocalizations.messagesFor('zh');
  Set<String> slots(String value) =>
      RegExp(r'\{\w+\}').allMatches(value).map((m) => m[0]!).toSet();
  for (final code in ['ja', 'ko']) {
    final ja = code == 'ja';
    test('$code covers the full interface and preserves every placeholder', () {
      final messages = AppLocalizations.messagesFor(code);
      expect(messages.keys.toSet(), zh.keys.toSet());
      for (final key in zh.keys) {
        expect(messages[key]!.trim(), isNotEmpty, reason: key);
        expect(slots(messages[key]!), slots(zh[key]!), reason: key);
      }
      expect(
          resolveAppLocale(
              [const Locale('it'), Locale(code, ja ? 'JP' : 'KR')]),
          Locale(code));
    });
    test('$code keeps the journal intact when exporting localized headings',
        () {
      final now = DateTime(2026, 12, 22, 14, 30);
      const diary = '我今天写了「保存」、{0}、한국어、ありがとう。';
      final entry = Record(
          id: '1',
          type: RecordType.quickNote,
          transcription: diary,
          createdAt: now,
          updatedAt: now);
      final formatter = ExportFormatter(JournalCopy(code));
      for (final format in [
        ExportFormat.markdown,
        ExportFormat.csv,
        ExportFormat.json
      ]) {
        final out = formatter
            .combinedExport(records: [entry], insights: [], format: format);
        expect(out, contains(diary));
        if (format == ExportFormat.csv) {
          expect(out, contains(ja ? '日付,時刻' : '날짜,시간'));
        }
        if (format == ExportFormat.markdown) {
          expect(out, contains(ja ? 'データエクスポート' : '데이터 내보내기'));
        }
      }
    });
    test('$code has an offline translation for every bundled quote', () async {
      final raw =
          jsonDecode(await rootBundle.loadString('assets/data/quotes.json'))
              as List;
      expect(raw, isNotEmpty);
      for (final item in raw) {
        final quote = Quote.fromJson(item);
        expect(quote.localizedContent(code), isNot(quote.content),
            reason: quote.id);
        expect(quote.localizedContent(code), isNot(quote.contentEn),
            reason: quote.id);
      }
    });
    testWidgets('$code displays the full localized onboarding example',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        supportedLocales: appLocales,
        locale: Locale(code),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates
        ],
        home: NVCOnboardingScreen(onComplete: () {}),
      ));
      // The localization delegates load before the route starts its typing animation.
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(
          find.text(ja ? '今日、会議で話を遮られて、いらいらした。' : '오늘 회의에서 말을 끊겨서 짜증이 났다.',
              findRichText: true),
          findsOneWidget);
      expect(find.text(ja ? '自分でも書いてみる' : '이제 직접 써 보기'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
