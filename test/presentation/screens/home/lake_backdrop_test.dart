import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mindflow/presentation/screens/home/lake_backdrop.dart';

void main() {
  testWidgets(
      'the landscape moves below the reading area and freezes in place when hidden or motion is reduced',
      (tester) async {
    final key = GlobalKey();
    Future<void> scene({bool selected = true, bool reduced = false}) async {
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: TickerMode(
              enabled: selected,
              child: Center(
                child: RepaintBoundary(
                    key: key,
                    child: const SizedBox(
                        width: 240, height: 400, child: LakeBackdrop())),
              )),
        ),
      ));
    }

    Future<Uint8List> pixels() async => (await tester.runAsync(() async {
          final layer =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final frame = await layer.toImage();
          try {
            final data =
                await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
            return data!.buffer.asUint8List();
          } finally {
            frame.dispose();
          }
        }))!;

    await scene();
    await tester.pump();
    final start = await pixels();
    await tester.pump(const Duration(seconds: 3));
    final moving = await pixels();
    expect(listEquals(moving, start), isFalse);
    const skyBytes = 240 * 180 * 4;
    expect(listEquals(moving.sublist(0, skyBytes), start.sublist(0, skyBytes)),
        isTrue);

    for (final pause in ['tab', 'accessibility', 'background']) {
      if (pause == 'background') {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      } else {
        await scene(
            selected: pause != 'tab', reduced: pause == 'accessibility');
      }
      await tester.pump();
      final still = await pixels();
      await tester.pump(const Duration(seconds: 9));
      expect(listEquals(await pixels(), still), isTrue, reason: pause);
      expect(tester.binding.transientCallbackCount, 0, reason: pause);
      if (pause == 'background') {
        tester.binding
            .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      } else {
        await scene();
      }
      await tester.pump();
      expect(listEquals(await pixels(), still), isTrue,
          reason: 'no jump on resume');
      await tester.pump(const Duration(seconds: 2));
      expect(listEquals(await pixels(), still), isFalse);
    }
  });
}
