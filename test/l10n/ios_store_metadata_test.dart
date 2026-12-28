import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS listing metadata is iPhone-only and keeps all four languages', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final widgetPlist = File('ios/VoiceWidget/Info.plist').readAsStringSync();
    final project = File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();

    expect(plist, contains('<string>\$(DEVELOPMENT_LANGUAGE)</string>'));
    expect(plist, contains('<string>zh-Hans</string>'));
    expect(plist, contains('<string>en</string>'));
    expect(plist, contains('<string>ja</string>'));
    expect(plist, contains('<string>ko</string>'));
    expect(plist, isNot(contains('UISupportedInterfaceOrientations~ipad')));

    expect(widgetPlist, contains('<string>zh-Hans</string>'));
    expect(widgetPlist, contains('<string>en</string>'));
    expect(widgetPlist, contains('<string>ja</string>'));
    expect(widgetPlist, contains('<string>ko</string>'));

    expect(project, contains('developmentRegion = "zh-Hans";'));
    expect(project, contains('"zh-Hans"'));
    expect(project, contains('\t\t\t\tja,'));
    expect(project, contains('\t\t\t\tko,'));
    expect(project, isNot(contains('TARGETED_DEVICE_FAMILY = "1,2";')));
    expect(
      'TARGETED_DEVICE_FAMILY = 1;'.allMatches(project).length,
      greaterThanOrEqualTo(6),
    );

    for (final locale in ['zh-Hans', 'en', 'ja', 'ko']) {
      expect(
        File('ios/Runner/$locale.lproj/InfoPlist.strings').existsSync(),
        isTrue,
        reason: locale,
      );
    }
  });
}
