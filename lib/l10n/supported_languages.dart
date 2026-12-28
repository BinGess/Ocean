import 'dart:ui';

const appLanguageNames = {
  'zh': '中文',
  'en': 'English',
  'ja': '日本語',
  'ko': '한국어'
};
const appLocales = [Locale('zh'), Locale('en'), Locale('ja'), Locale('ko')];

Locale resolveAppLocale(List<Locale>? preferred,
    [Iterable<Locale> supported = appLocales]) {
  for (final requested in preferred ?? const <Locale>[]) {
    for (final language in supported) {
      if (requested.languageCode == language.languageCode) return language;
    }
  }
  return const Locale('zh');
}
