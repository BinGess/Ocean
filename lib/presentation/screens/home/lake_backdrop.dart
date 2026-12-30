import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../core/services/home_backdrop_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';

/// The still landscape is cached separately. A tick only repaints the small
/// moving details; it does not rebuild the journal or redraw the ridgelines.
class LakeBackdrop extends StatefulWidget {
  const LakeBackdrop({
    super.key,
    this.theme = HomeBackdropTheme.lake,
  });

  final HomeBackdropTheme theme;

  /// Returns a static-only painter for lightweight theme picker previews.
  static CustomPainter previewPainter(HomeBackdropTheme theme) =>
      _stillPainterFor(theme);

  @override
  State<LakeBackdrop> createState() => _LakeBackdropState();
}

CustomPainter _stillPainterFor(HomeBackdropTheme theme) => switch (theme) {
      HomeBackdropTheme.lake => const _StillLake(),
      HomeBackdropTheme.warmPaper => const _StillWarmPaper(),
      HomeBackdropTheme.cherryBreeze => const _StillCherryBreeze(),
      HomeBackdropTheme.wheatField => const _StillWheatField(),
      HomeBackdropTheme.sunsetLighthouse => const _StillSunsetLighthouse(),
      HomeBackdropTheme.mistyHills => const _StillMistyHills(),
      HomeBackdropTheme.morningMeadow => const _StillMorningMeadow(),
      HomeBackdropTheme.rainyWindow => const _StillRainyWindow(),
      HomeBackdropTheme.snowyCabin => const _StillSnowyCabin(),
      HomeBackdropTheme.moonlitLake => const _StillMoonlitLake(),
    };

CustomPainter _animatedPainterFor(
        HomeBackdropTheme theme, Animation<double> tide) =>
    switch (theme) {
      HomeBackdropTheme.lake => _LakeDetails(tide),
      HomeBackdropTheme.warmPaper => _WarmPaperDetails(tide),
      HomeBackdropTheme.cherryBreeze => _CherryBreezeDetails(tide),
      HomeBackdropTheme.wheatField => _WheatFieldDetails(tide),
      HomeBackdropTheme.sunsetLighthouse => _SunsetLighthouseDetails(tide),
      HomeBackdropTheme.mistyHills => _MistyHillsDetails(tide),
      HomeBackdropTheme.morningMeadow => _MorningMeadowDetails(tide),
      HomeBackdropTheme.rainyWindow => _RainyWindowDetails(tide),
      HomeBackdropTheme.snowyCabin => _SnowyCabinDetails(tide),
      HomeBackdropTheme.moonlitLake => _MoonlitLakeDetails(tide),
    };

class _LakeBackdropState extends State<LakeBackdrop>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _tide;
  bool _visible = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _foreground = binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    binding.addObserver(this);
    _tide =
        AnimationController(vsync: this, duration: const Duration(seconds: 64));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _syncPlayback();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncPlayback();
  }

  void _syncPlayback() {
    final playing = _visible && _foreground;
    if (playing == _tide.isAnimating) return;
    if (playing) {
      _tide.repeat();
    } else {
      _tide.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.of(context, const Duration(milliseconds: 420));
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (currentChild, previousChildren) => Stack(
            fit: StackFit.expand,
            children: [
              ...previousChildren,
              if (currentChild != null) currentChild,
            ],
          ),
          child: Stack(
            key: ValueKey<HomeBackdropTheme>(widget.theme),
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: _stillPainterFor(widget.theme),
                  isComplex: true,
                ),
              ),
              RepaintBoundary(
                child: CustomPaint(
                  painter: _animatedPainterFor(widget.theme, _tide),
                  willChange: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// Shared helpers
// ============================================================================

const _turn = 2 * math.pi;

void _wash(Canvas canvas, Rect area, List<Color> colors,
    {List<double>? stops}) {
  final paint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: colors,
      stops: stops,
    ).createShader(area);
  canvas.drawRect(area, paint);
}

void _drawRidge(
  Canvas canvas,
  double w,
  double unit,
  List<double> heights,
  Color color,
  double base,
  math.Random random, {
  double bottomAlpha = .18,
  double roughness = .005,
}) {
  final path = Path()..moveTo(0, base);
  var noise = 0.0;
  for (var i = 0; i <= 420; i++) {
    final x = i / 420;
    final t = x * (heights.length - 1);
    final n = math.min(t.floor(), heights.length - 2);
    final f = (1 - math.cos((t - n) * math.pi)) / 2;
    noise = noise * .78 + (random.nextDouble() - .5) * roughness;
    final y = heights[n] * (1 - f) +
        heights[n + 1] * f +
        noise +
        .004 * math.sin(x * 65);
    path.lineTo(x * w, base - y * unit);
  }
  path.lineTo(w, base);
  path.close();
  canvas.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color, color.withValues(alpha: bottomAlpha)],
      ).createShader(path.getBounds()),
  );
}

/// Positions and weights are sampled once. Nearby wavelets catch the light
/// together, rather than blinking independently like particles.
class _Wavelet {
  const _Wavelet(this.x, this.depth, this.width, this.phase);
  final double x, depth, width, phase;
}

List<_Wavelet> _wavelets(int count, int seed) {
  final r = math.Random(seed);
  return List.generate(
      count,
      (_) => _Wavelet(r.nextDouble() - .5, r.nextDouble(), r.nextDouble(),
          r.nextDouble() * _turn),
      growable: false);
}

// ============================================================================
// 1. 湖畔轻舟 (Default: Still Lake)
// ============================================================================

class _StillLake extends CustomPainter {
  const _StillLake();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .675;
    final sun = Offset(w * .65, horizon - unit * .115);
    final random = math.Random(41);
    final paint = Paint();

    _wash(canvas, Offset.zero & size, const [
      Color(0xffedf4f2),
      Color(0xfffffcf5),
      Color(0xffffebd4),
      Color(0xffdae6de)
    ]);
    final halo = Rect.fromCircle(center: sun, radius: unit * .42);
    canvas.drawOval(
        halo,
        Paint()
          ..shader = const RadialGradient(
                  colors: [Color(0xffffd495), Color(0x00ffe8c5)])
              .createShader(halo));
    canvas.drawCircle(sun, unit * .059, paint..color = const Color(0xfffffbed));

    // Successive ridges dissolve into the haze near the water.
    _drawRidge(
        canvas,
        w,
        unit,
        [
          .24,
          .20,
          .215,
          .16,
          .14,
          .17,
          .115,
          .125,
          .085,
          .069,
          .04,
          .045,
          .078,
          .11,
          .098,
          .143,
          .16
        ],
        const Color(0xffbebdb2),
        horizon,
        random);
    _drawRidge(
        canvas,
        w,
        unit,
        [
          .18,
          .145,
          .13,
          .09,
          .106,
          .073,
          .047,
          .043,
          .02,
          .012,
          .033,
          .055,
          .072,
          .105
        ],
        const Color(0xff8ba8a9),
        horizon,
        random);
    _drawRidge(
        canvas,
        w,
        unit,
        [.08, .091, .056, .038, .008, -.01, -.02, 0, .02, .037, .065, .075],
        const Color(0xff668e95),
        horizon,
        random);
    _wash(canvas, Rect.fromLTRB(0, horizon, w, h), const [
      Color(0xffe5e7db),
      Color(0xffaccacc),
      Color(0xff83aab0),
      Color(0xff72979f)
    ]);
    paint.strokeCap = StrokeCap.round;
    // Distant, low-contrast texture. Sunlight is painted by the moving layer.
    for (var i = 0; i < 320; i++) {
      final t = random.nextDouble();
      final x = w * random.nextDouble();
      final y = horizon + t * (h - horizon);
      paint.color =
          const Color(0xfff4faf5).withValues(alpha: random.nextDouble() * .23);
      paint.strokeWidth = .4 + random.nextDouble() * .8;
      final len = unit * (.012 + .04 * t) * random.nextDouble();
      canvas.drawLine(Offset(x - len, y), Offset(x + len, y), paint);
    }
    void shore(bool right, double depth, double width) {
      canvas.save();
      if (right) {
        canvas.translate(w, 0);
        canvas.scale(-1, 1);
      }
      final y = horizon + unit * depth;
      final length = w * width;
      final path = Path()..moveTo(0, y);
      for (var i = 0; i <= 160; i++) {
        final t = i / 160;
        final rise = unit *
            (1 - t) *
            (.071 + .013 * math.sin(t * 10) + .012 * random.nextDouble());
        path.lineTo(t * length, y - rise);
      }
      canvas.drawPath(path, paint..color = const Color(0xff62888b));
      canvas.translate(0, 2 * y);
      canvas.scale(1, -1);
      canvas.drawPath(path, paint..color = const Color(0x2662888b));
      canvas.restore();
    }

    shore(true, .013, .188);
    shore(false, .048, .30);
  }

  @override
  bool shouldRepaint(_StillLake oldDelegate) => false;
}

class _LakeDetails extends CustomPainter {
  _LakeDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _gold = _wavelets(100, 47);
  static final _silver = _wavelets(34, 83);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .675;
    final a = _turn * tide.value;
    final ink = Paint()..strokeCap = StrokeCap.round;

    // Thin at the horizon, broader and broken towards the viewer.
    void water(List<_Wavelet> marks, bool sunlit) {
      for (final mark in marks) {
        final d = mark.depth;
        final swell = math.sin(a * 9 - d * 23 + mark.x * 2);
        final drift = math.sin(a * 5 + mark.phase + d * 11);
        final x = sunlit
            ? w * .65 +
                unit * (mark.x * (.065 + d * .30) + .010 * swell + .005 * drift)
            : w * (.5 + mark.x) + unit * .010 * drift;
        final y = horizon +
            (h - horizon) * (sunlit ? .012 + .95 * d : .14 + .84 * d) +
            unit * .002 * swell;
        final strength = .5 +
            .5 *
                math.sin(
                    a * 9 - d * 23 + mark.x * 2 + .52 * math.sin(mark.phase));
        final len = unit *
            (.002 + d * .005 + .012 * mark.width) *
            (.55 + .8 * strength);
        ink
          ..color = sunlit
              ? const Color(0xfffff1c3)
                  .withValues(alpha: (.19 + .62 * strength) * (1 - .68 * d))
              : const Color(0xffeff8f2).withValues(alpha: .08 + .18 * strength)
          ..strokeWidth = .55 + .55 * mark.width + .55 * d;
        canvas.drawLine(Offset(x - len, y), Offset(x + len, y), ink);
      }
    }

    water(_silver, false);
    water(_gold, true);

    final swell = math.sin(a * 12);
    canvas.save();
    canvas.translate(w * .425 + unit * .040 * math.sin(a * 2),
        horizon + unit * (.101 + .0027 * swell));
    canvas.scale(unit / 390);
    // Broken reflections stretch on the water but do not tilt with the mast.
    for (var i = 0; i < 8; i++) {
      final bend = math.sin(a * 12 - i * .55);
      final y = 7.0 + i * 2.3 + .65 * bend;
      final half = (8 - i * .74) * (1 + .15 * bend);
      ink
        ..color = i < 2 ? const Color(0x48486470) : const Color(0x9afff3d4)
        ..strokeWidth = 1.15;
      canvas.drawLine(
          Offset(1.6 * bend - half, y), Offset(1.6 * bend + half, y), ink);
    }
    canvas.rotate(.029 * math.sin(a * 12 - .6) + .009 * math.sin(a * 5));
    canvas.drawPath(_hull, ink..color = const Color(0xff42626c));
    canvas.drawPath(_mainsail, ink..color = const Color(0xfffffcf1));
    canvas.drawPath(_jib, ink..color = const Color(0xffffe6bc));
    canvas.restore();

    // The flock wraps only when every bird is beyond the edge of the scene.
    final travel = (tide.value + .325) % 1;
    final flockX = w * (-.19 + 1.38 * travel);
    for (final (dx, altitude, scale, lag) in const [
      (-.068, .263, 1.0, .1),
      (.0, .296, .72, 1.8),
      (.042, .252, .54, 3.4)
    ]) {
      canvas.save();
      canvas.translate(
          flockX + dx * unit + unit * .003 * math.sin(a * 3 + lag),
          horizon -
              unit *
                  (altitude +
                      .021 * math.sin(a * 2) +
                      .006 * math.sin(a * 5 + lag)));
      canvas.scale(scale * unit / 390);
      // A short burst of wingbeats followed by a longer glide.
      final lift = math.max(0.0, math.cos(a * 8 + lag));
      final beat = 3.8 * lift * lift * math.sin(a * 57 + lag);
      final bank = math.sin(a * 6 + lag);
      canvas.rotate(.065 * bank);
      final path = Path()
        ..moveTo(-9, -3.4 + beat)
        ..quadraticBezierTo(-4, -4.9 + .5 * beat, 0, -.3)
        ..quadraticBezierTo(3.8, -5.8 + .5 * beat, 10, -6.2 + beat)
        ..quadraticBezierTo(4, -3.8 + .45 * beat, .4, 1.4)
        ..quadraticBezierTo(-4, -2.5 + .45 * beat, -9, -3.4 + beat)
        ..close();
      canvas.drawPath(path, ink..color = const Color(0xff758b8c));
      canvas.restore();
    }
  }

  static final _hull = Path()
    ..moveTo(-13, 0)
    ..lineTo(13, 0)
    ..lineTo(8, 4)
    ..lineTo(-9, 4)
    ..close();
  static final _mainsail = Path()
    ..moveTo(-1, -33)
    ..lineTo(-1, -2)
    ..lineTo(-12, -2)
    ..quadraticBezierTo(-5, -13, -1, -33);
  static final _jib = Path()
    ..moveTo(1, -27)
    ..lineTo(11, -3)
    ..lineTo(1, -2)
    ..close();

  @override
  bool shouldRepaint(_LakeDetails oldDelegate) => tide != oldDelegate.tide;
}

// ============================================================================
// 2. 暖纸晨光 (Classic Warm Paper Gradient)
// ============================================================================

class _StillWarmPaper extends CustomPainter {
  const _StillWarmPaper();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final random = math.Random(19);

    _wash(
      canvas,
      Offset.zero & size,
      AppColors.homeBackgroundGradient,
      stops: const [0.0, 0.56, 1.0],
    );

    // Soft warm amber glow nestled near the lower right corner.
    final sunGlow = Rect.fromCircle(
      center: Offset(w * .76, h * .76),
      radius: unit * .72,
    );
    canvas.drawOval(
      sunGlow,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x55F7D7A8), Color(0x00FFF0D6)],
        ).createShader(sunGlow),
    );

    // Subtle warm sunlit arc softly grounding the bottom edge.
    final warmArc = Path()
      ..moveTo(0, h * .85)
      ..quadraticBezierTo(w * .52, h * .78, w, h * .87)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      warmArc,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x28E8C79B), Color(0x42E2BA86)],
        ).createShader(Rect.fromLTRB(0, h * .78, w, h)),
    );

    // Restrained botanical twig accent peeking gently from the bottom-left.
    final stemPaint = Paint()
      ..color = const Color(0xFFB59772).withValues(alpha: 0.26)
      ..strokeWidth = 1.15
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final stem = Path()
      ..moveTo(w * .03, h * .98)
      ..quadraticBezierTo(w * .11, h * .86, w * .23, h * .77);
    canvas.drawPath(stem, stemPaint);

    final leafPaint = Paint();
    void drawLeaf(Offset anchor, double angle, double len, double width,
        double alpha) {
      canvas.save();
      canvas.translate(anchor.dx, anchor.dy);
      canvas.rotate(angle);
      final leaf = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(len * .45, -width, len, 0)
        ..quadraticBezierTo(len * .45, width, 0, 0)
        ..close();
      leafPaint.color = const Color(0xFFBA9B72).withValues(alpha: alpha);
      canvas.drawPath(leaf, leafPaint);
      canvas.restore();
    }

    drawLeaf(Offset(w * .09, h * .90), -0.95, unit * .065, unit * .020, 0.16);
    drawLeaf(Offset(w * .12, h * .86), -0.22, unit * .068, unit * .021, 0.18);
    drawLeaf(Offset(w * .17, h * .82), -1.05, unit * .058, unit * .018, 0.17);
    drawLeaf(Offset(w * .20, h * .79), -0.35, unit * .052, unit * .016, 0.15);
    drawLeaf(Offset(w * .23, h * .77), -0.72, unit * .044, unit * .014, 0.14);

    // Delicate paper-fiber texture.
    final grain = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 180; i++) {
      final x = w * random.nextDouble();
      final y = h * random.nextDouble();
      final len = 1.0 + random.nextDouble() * 3.5;
      grain
        ..color = const Color(0xFF9A7B56)
            .withValues(alpha: 0.02 + random.nextDouble() * 0.03)
        ..strokeWidth = 0.6;
      canvas.drawLine(Offset(x, y), Offset(x + len, y + 0.4), grain);
    }
  }

  @override
  bool shouldRepaint(_StillWarmPaper oldDelegate) => false;
}

class _WarmPaperDetails extends CustomPainter {
  _WarmPaperDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _motes = _wavelets(18, 29);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final a = _turn * tide.value;

    // Gentle breathing sunlit aura below the reading area.
    final pulse = 0.5 + 0.5 * math.sin(a * 4);
    final auraCenter = Offset(
      w * (.72 + .03 * math.sin(a * 2)),
      h * (.78 + .015 * math.cos(a * 3)),
    );
    final auraRect =
        Rect.fromCircle(center: auraCenter, radius: unit * (.46 + .05 * pulse));
    canvas.drawOval(
      auraRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE0B2).withValues(alpha: 0.16 + 0.10 * pulse),
            const Color(0x00FFE8C5),
          ],
        ).createShader(auraRect),
    );

    // Subtle floating sunlit dust motes strictly below y = 0.55 * h.
    final paint = Paint();
    for (final m in _motes) {
      final x = w * (.5 + m.x * .86) + unit * .02 * math.sin(a * 3 + m.phase);
      final y =
          h * (.58 + .36 * m.depth) + unit * .014 * math.cos(a * 4 + m.phase);
      final alpha = 0.08 + 0.14 * (0.5 + 0.5 * math.sin(a * 6 + m.phase));
      paint.color = const Color(0xFFC4A57B).withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), 1.1 + m.width * 1.4, paint);
    }
  }

  @override
  bool shouldRepaint(_WarmPaperDetails oldDelegate) => tide != oldDelegate.tide;
}

// ============================================================================
// 3. 暮色灯塔 (Dusk Beacon - Pro)
// ============================================================================

class _StillSunsetLighthouse extends CustomPainter {
  const _StillSunsetLighthouse();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .67;
    final sun = Offset(w * .34, horizon - unit * .085);
    final random = math.Random(73);
    final paint = Paint();

    // Soft apricot-to-warm-dusk sky (keeps top reading zone bright & legible).
    _wash(
      canvas,
      Offset.zero & size,
      const [
        Color(0xFFFAF5F0),
        Color(0xFFFCF0E3),
        Color(0xFFF6D5BC),
        Color(0xFFD9B8B2),
      ],
      stops: const [0.0, 0.36, 0.62, 0.72],
    );

    // Warm setting sun & glow.
    final halo = Rect.fromCircle(center: sun, radius: unit * .46);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xCCF7B882), Color(0x00F6D5BC)],
        ).createShader(halo),
    );
    canvas.drawCircle(sun, unit * .062, paint..color = const Color(0xFFFFF5E2));

    // Distant coastal ridges.
    _drawRidge(
      canvas,
      w,
      unit,
      [.14, .11, .09, .06, .04, .055, .08, .06, .045, .07, .12, .16],
      const Color(0xFFB3989E),
      horizon,
      random,
      bottomAlpha: .22,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.06, .045, .025, .01, .0, .01, .025, .045, .075, .11],
      const Color(0xFF7D7B89),
      horizon,
      random,
      bottomAlpha: .28,
    );

    // Dusk ocean gradient.
    _wash(
      canvas,
      Rect.fromLTRB(0, horizon, w, h),
      const [
        Color(0xFFE5C4B4),
        Color(0xFFA7A3AE),
        Color(0xFF738596),
        Color(0xFF566B7D),
      ],
    );

    // Calm distant water grain.
    paint.strokeCap = StrokeCap.round;
    for (var i = 0; i < 240; i++) {
      final t = random.nextDouble();
      final x = w * random.nextDouble();
      final y = horizon + t * (h - horizon);
      paint
        ..color = const Color(0xFFFFE9D6)
            .withValues(alpha: random.nextDouble() * .16)
        ..strokeWidth = .45 + random.nextDouble() * .7;
      final len = unit * (.014 + .038 * t) * random.nextDouble();
      canvas.drawLine(Offset(x - len, y), Offset(x + len, y), paint);
    }

    // Right headland + slender lighthouse silhouette.
    final capeY = horizon + unit * .025;
    final cape = Path()
      ..moveTo(w, capeY)
      ..lineTo(w * .64, capeY)
      ..quadraticBezierTo(w * .74, capeY - unit * .045, w * .84,
          capeY - unit * .062)
      ..lineTo(w, capeY - unit * .078)
      ..close();
    canvas.drawPath(cape, paint..color = const Color(0xFF535D6B));

    // Subtle cape reflection.
    canvas.save();
    canvas.translate(0, 2 * capeY);
    canvas.scale(1, -1);
    canvas.drawPath(cape, paint..color = const Color(0x28535D6B));
    canvas.restore();

    // Lighthouse tower on headland.
    final towerBase = Offset(w * .80, capeY - unit * .053);
    final s = unit / 390;
    canvas.save();
    canvas.translate(towerBase.dx, towerBase.dy);
    canvas.scale(s);
    final tower = Path()
      ..moveTo(-5.5, 0)
      ..lineTo(-3.2, -34)
      ..lineTo(3.2, -34)
      ..lineTo(5.5, 0)
      ..close();
    canvas.drawPath(tower, paint..color = const Color(0xFFEDE2D6));
    // Lantern gallery & roof.
    canvas.drawRect(const Rect.fromLTRB(-4.5, -36, 4.5, -33.5),
        paint..color = const Color(0xFF475361));
    canvas.drawRect(const Rect.fromLTRB(-2.8, -41.5, 2.8, -36),
        paint..color = const Color(0xFFFFE4A8));
    final roof = Path()
      ..moveTo(-4.2, -41.5)
      ..lineTo(0, -46.5)
      ..lineTo(4.2, -41.5)
      ..close();
    canvas.drawPath(roof, paint..color = const Color(0xFF475361));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StillSunsetLighthouse oldDelegate) => false;
}

class _SunsetLighthouseDetails extends CustomPainter {
  _SunsetLighthouseDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _amber = _wavelets(90, 61);
  static final _dusk = _wavelets(30, 97);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .67;
    final a = _turn * tide.value;
    final ink = Paint()..strokeCap = StrokeCap.round;

    // Shimmering sunset reflection path.
    for (final mark in _amber) {
      final d = mark.depth;
      final swell = math.sin(a * 8 - d * 21 + mark.x * 2);
      final drift = math.sin(a * 4 + mark.phase + d * 10);
      final x = w * .34 +
          unit * (mark.x * (.07 + d * .32) + .010 * swell + .005 * drift);
      final y = horizon + (h - horizon) * (.015 + .92 * d) + unit * .002 * swell;
      final strength = .5 +
          .5 * math.sin(a * 8 - d * 21 + mark.x * 2 + .48 * math.sin(mark.phase));
      final len =
          unit * (.003 + d * .006 + .013 * mark.width) * (.55 + .75 * strength);
      ink
        ..color = const Color(0xFFFFD8A6)
            .withValues(alpha: (.18 + .56 * strength) * (1 - .62 * d))
        ..strokeWidth = .55 + .55 * mark.width + .5 * d;
      canvas.drawLine(Offset(x - len, y), Offset(x + len, y), ink);
    }

    for (final mark in _dusk) {
      final d = mark.depth;
      final drift = math.sin(a * 5 + mark.phase + d * 9);
      final x = w * (.5 + mark.x) + unit * .012 * drift;
      final y = horizon + (h - horizon) * (.16 + .80 * d);
      final strength = .5 + .5 * math.sin(a * 7 + mark.phase);
      final len = unit * (.005 + .014 * mark.width);
      ink
        ..color = const Color(0xFFF3DDD0).withValues(alpha: .07 + .14 * strength)
        ..strokeWidth = .55 + .45 * d;
      canvas.drawLine(Offset(x - len, y), Offset(x + len, y), ink);
    }

    // Gently pulsing lighthouse beacon halo + beam.
    final s = unit / 390;
    final lantern = Offset(
      w * .80,
      horizon + unit * .025 - unit * .053 - 38.5 * s,
    );
    final beacon = 0.45 + 0.55 * math.sin(a * 10);
    final glowRect =
        Rect.fromCircle(center: lantern, radius: unit * (.07 + .05 * beacon));
    canvas.drawOval(
      glowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE7A8).withValues(alpha: 0.45 + 0.35 * beacon),
            const Color(0x00FFE7A8),
          ],
        ).createShader(glowRect),
    );

    // Sweeping soft beam to the left.
    final beam = Path()
      ..moveTo(lantern.dx, lantern.dy)
      ..lineTo(lantern.dx - unit * .34, lantern.dy - unit * .035)
      ..lineTo(lantern.dx - unit * .34, lantern.dy + unit * .045)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: [
            const Color(0xFFFFE7A8).withValues(alpha: 0.24 * beacon),
            const Color(0x00FFE7A8),
          ],
        ).createShader(beam.getBounds()),
    );

    // Soft lighthouse reflection on the water below.
    for (var i = 0; i < 6; i++) {
      final bend = math.sin(a * 9 - i * .6);
      final ry = horizon + unit * (.055 + i * .018);
      final half = unit * (.016 - i * .0016) * (0.85 + 0.3 * beacon);
      ink
        ..color = const Color(0xFFFFE3A3)
            .withValues(alpha: (0.28 + 0.24 * beacon) * (1 - i * 0.13))
        ..strokeWidth = 1.1;
      canvas.drawLine(
        Offset(lantern.dx + bend * 2 - half, ry),
        Offset(lantern.dx + bend * 2 + half, ry),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_SunsetLighthouseDetails oldDelegate) =>
      tide != oldDelegate.tide;
}

// ============================================================================
// 4. 山间听雾 (Misty Ridges - Pro)
// ============================================================================

class _StillMistyHills extends CustomPainter {
  const _StillMistyHills();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .71;
    final random = math.Random(109);

    _wash(
      canvas,
      Offset.zero & size,
      const [
        Color(0xFFF5F8F6),
        Color(0xFFFAFBF9),
        Color(0xFFE7F0EC),
        Color(0xFFD5E3DF),
      ],
      stops: const [0.0, 0.42, 0.68, 0.78],
    );

    // Veiled morning sun behind mist.
    final sun = Offset(w * .28, horizon - unit * .17);
    final halo = Rect.fromCircle(center: sun, radius: unit * .34);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x99FFFDF7), Color(0x00F5F8F6)],
        ).createShader(halo),
    );
    canvas.drawCircle(sun, unit * .045, Paint()..color = const Color(0xDDFDFCF7));

    // Four receding ink-wash celadon ridges.
    _drawRidge(
      canvas,
      w,
      unit,
      [.27, .24, .22, .19, .21, .16, .13, .15, .11, .09, .13, .17, .20, .23],
      const Color(0xFFC5D4CE),
      horizon,
      random,
      bottomAlpha: .08,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.19, .17, .14, .16, .12, .08, .06, .09, .12, .10, .14, .16],
      const Color(0xFF9BB4B0),
      horizon,
      random,
      bottomAlpha: .12,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.12, .10, .07, .05, .03, .02, .045, .07, .09, .06, .08],
      const Color(0xFF759693),
      horizon,
      random,
      bottomAlpha: .18,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.06, .04, .015, -.01, -.015, .0, .02, .04, .055],
      const Color(0xFF567977),
      horizon,
      random,
      bottomAlpha: .26,
    );

    // Pale jade mirror lake below.
    _wash(
      canvas,
      Rect.fromLTRB(0, horizon, w, h),
      const [
        Color(0xFFDCE7E3),
        Color(0xFFBACFCA),
        Color(0xFF94B2AE),
        Color(0xFF7B9D9A),
      ],
    );
  }

  @override
  bool shouldRepaint(_StillMistyHills oldDelegate) => false;
}

class _MistyHillsDetails extends CustomPainter {
  _MistyHillsDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _ripples = _wavelets(42, 131);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .71;
    final a = _turn * tide.value;

    // Three translucent mist ribbons drifting gently through the lower valley.
    for (final (yRatio, widthRatio, heightRatio, speed, phase, alpha) in const [
      (0.58, 0.78, 0.085, 1.0, 0.2, 0.42),
      (0.64, 0.86, 0.095, -0.8, 2.1, 0.48),
      (0.70, 0.72, 0.075, 0.6, 4.0, 0.36),
    ]) {
      final cx = w * (0.5 + 0.16 * math.sin(a * speed + phase));
      final cy = h * yRatio;
      final rect = Rect.fromCenter(
        center: Offset(cx, cy),
        width: w * widthRatio,
        height: unit * heightRatio * 2.2,
      );
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFF6FAF8).withValues(alpha: alpha),
              const Color(0x00F6FAF8),
            ],
          ).createShader(rect),
      );
    }

    // Quiet jade water ripples.
    final ink = Paint()..strokeCap = StrokeCap.round;
    for (final mark in _ripples) {
      final d = mark.depth;
      final drift = math.sin(a * 4 + mark.phase + d * 8);
      final x = w * (.5 + mark.x) + unit * .014 * drift;
      final y = horizon + (h - horizon) * (.08 + .86 * d);
      final strength = .5 + .5 * math.sin(a * 6 + mark.phase);
      final len = unit * (.006 + .018 * mark.width) * (.6 + .6 * strength);
      ink
        ..color = const Color(0xFFF0F7F4).withValues(alpha: .10 + .16 * strength)
        ..strokeWidth = .5 + .45 * d;
      canvas.drawLine(Offset(x - len, y), Offset(x + len, y), ink);
    }
  }

  @override
  bool shouldRepaint(_MistyHillsDetails oldDelegate) => tide != oldDelegate.tide;
}

// ============================================================================
// 5. 静夜月湖 (Moonlit Bay - Pro Dark)
// ============================================================================

class _StillMoonlitLake extends CustomPainter {
  const _StillMoonlitLake();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .675;
    final moon = Offset(w * .74, horizon - unit * .155);
    final random = math.Random(157);
    final paint = Paint();

    // Deep serene indigo-to-slate night sky.
    _wash(
      canvas,
      Offset.zero & size,
      const [
        Color(0xFF141E2C),
        Color(0xFF1B2B3F),
        Color(0xFF243B52),
        Color(0xFF2F4C63),
      ],
      stops: const [0.0, 0.35, 0.62, 0.72],
    );

    // Subtle static stars in the upper night sky.
    for (var i = 0; i < 48; i++) {
      final x = w * random.nextDouble();
      final y = horizon * (0.04 + 0.66 * random.nextDouble());
      final r = 0.55 + random.nextDouble() * 0.9;
      paint.color = const Color(0xFFEAF2FA)
          .withValues(alpha: 0.14 + random.nextDouble() * 0.32);
      canvas.drawCircle(Offset(x, y), r, paint);
    }

    // Crescent moon & soft lunar halo.
    final halo = Rect.fromCircle(center: moon, radius: unit * .36);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x55DCE9F7), Color(0x00243B52)],
        ).createShader(halo),
    );
    final moonR = unit * .048;
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: moon, radius: moonR)),
      Path()
        ..addOval(Rect.fromCircle(
          center: Offset(moon.dx + moonR * .38, moon.dy - moonR * .16),
          radius: moonR * .92,
        )),
    );
    canvas.drawPath(crescent, paint..color = const Color(0xFFF9F4E4));

    // Layered midnight mountain ridges.
    _drawRidge(
      canvas,
      w,
      unit,
      [.20, .17, .19, .14, .11, .13, .09, .07, .06, .08, .12, .15, .14],
      const Color(0xFF22374A),
      horizon,
      random,
      bottomAlpha: .4,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.11, .09, .06, .04, .02, .01, .03, .05, .08, .10],
      const Color(0xFF182A3A),
      horizon,
      random,
      bottomAlpha: .55,
    );

    // Tranquil dark lake.
    _wash(
      canvas,
      Rect.fromLTRB(0, horizon, w, h),
      const [
        Color(0xFF233B4E),
        Color(0xFF1A2E3F),
        Color(0xFF132333),
        Color(0xFF0E1B28),
      ],
    );

    // Foreground dark shore.
    final shoreY = horizon + unit * .055;
    final shore = Path()..moveTo(0, shoreY);
    for (var i = 0; i <= 120; i++) {
      final t = i / 120;
      final rise = unit * (1 - t) * (.062 + .012 * math.sin(t * 9));
      shore.lineTo(t * w * .34, shoreY - rise);
    }
    shore.lineTo(0, shoreY);
    shore.close();
    canvas.drawPath(shore, paint..color = const Color(0xFF101D2A));
  }

  @override
  bool shouldRepaint(_StillMoonlitLake oldDelegate) => false;
}

class _MoonlitLakeDetails extends CustomPainter {
  _MoonlitLakeDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _moonMarks = _wavelets(78, 173);
  static final _fireflies = _wavelets(14, 199);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .675;
    final a = _turn * tide.value;
    final ink = Paint()..strokeCap = StrokeCap.round;

    // Silver-warm moonlit ripples.
    for (final mark in _moonMarks) {
      final d = mark.depth;
      final swell = math.sin(a * 8 - d * 20 + mark.x * 2);
      final drift = math.sin(a * 4 + mark.phase + d * 9);
      final x = w * .74 +
          unit * (mark.x * (.055 + d * .26) + .009 * swell + .005 * drift);
      final y =
          horizon + (h - horizon) * (.015 + .92 * d) + unit * .002 * swell;
      final strength = .5 +
          .5 *
              math.sin(
                  a * 8 - d * 20 + mark.x * 2 + .5 * math.sin(mark.phase));
      final len =
          unit * (.002 + d * .005 + .011 * mark.width) * (.55 + .75 * strength);
      ink
        ..color = const Color(0xFFE6EEF7)
            .withValues(alpha: (.14 + .48 * strength) * (1 - .64 * d))
        ..strokeWidth = .55 + .5 * mark.width + .45 * d;
      canvas.drawLine(Offset(x - len, y), Offset(x + len, y), ink);
    }

    // Quiet silhouetted boat with a warm glowing lantern.
    final swell = math.sin(a * 10);
    final boatX = w * .38 + unit * .028 * math.sin(a * 2);
    final boatY = horizon + unit * (.105 + .0024 * swell);
    final s = unit / 390;
    final lanternPulse = 0.72 + 0.28 * math.sin(a * 14);

    canvas.save();
    canvas.translate(boatX, boatY);
    canvas.scale(s);

    // Warm lantern reflection on the dark water.
    for (var i = 0; i < 6; i++) {
      final bend = math.sin(a * 10 - i * .55);
      final ry = 7.0 + i * 2.5 + .5 * bend;
      final half = (6.5 - i * .75) * (0.9 + 0.15 * lanternPulse);
      ink
        ..color = const Color(0xFFFFD68A)
            .withValues(alpha: (0.42 - i * 0.055) * lanternPulse)
        ..strokeWidth = 1.1;
      canvas.drawLine(
          Offset(6 + 1.4 * bend - half, ry), Offset(6 + 1.4 * bend + half, ry), ink);
    }

    canvas.rotate(.022 * math.sin(a * 10 - .5));
    final hull = Path()
      ..moveTo(-14, 0)
      ..lineTo(14, 0)
      ..lineTo(9, 4.2)
      ..lineTo(-10, 4.2)
      ..close();
    canvas.drawPath(hull, ink..color = const Color(0xFF0D1722));
    // Mast + warm lantern dot.
    ink
      ..color = const Color(0xFF213547)
      ..strokeWidth = 1.2;
    canvas.drawLine(const Offset(5, 0), const Offset(5, -12), ink);
    const lanternCenter = Offset(6.5, -10.5);
    final lanternHalo = Rect.fromCircle(center: lanternCenter, radius: 13);
    canvas.drawOval(
      lanternHalo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD584).withValues(alpha: 0.55 * lanternPulse),
            const Color(0x00FFD584),
          ],
        ).createShader(lanternHalo),
    );
    canvas.drawCircle(
        lanternCenter, 2.0, ink..color = const Color(0xFFFFF3CC));
    canvas.restore();

    // Soft fireflies drifting near the lower shore (y >= 0.58 * h).
    final flyPaint = Paint();
    for (final f in _fireflies) {
      final x = w * (.06 + .44 * (f.x + .5)) + unit * .018 * math.sin(a * 3 + f.phase);
      final y =
          h * (.62 + .28 * f.depth) + unit * .014 * math.cos(a * 4 + f.phase);
      final glow = 0.5 + 0.5 * math.sin(a * 9 + f.phase);
      final alpha = 0.14 + 0.48 * glow * glow;
      flyPaint.color = const Color(0xFFFFE599).withValues(alpha: alpha * 0.32);
      canvas.drawCircle(Offset(x, y), 4.2 + f.width * 2.5, flyPaint);
      flyPaint.color = const Color(0xFFFFF4CC).withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), 1.1 + f.width * 0.7, flyPaint);
    }
  }

  @override
  bool shouldRepaint(_MoonlitLakeDetails oldDelegate) =>
      tide != oldDelegate.tide;
}

// ============================================================================
// 6. 樱风庭院 (Sakura Breeze)
// ============================================================================

class _StillCherryBreeze extends CustomPainter {
  const _StillCherryBreeze();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .70;
    final random = math.Random(211);
    final paint = Paint();

    // Soft ivory-blush spring morning sky.
    _wash(
      canvas,
      Offset.zero & size,
      const [
        Color(0xFFFFFCF9),
        Color(0xFFFFF5F0),
        Color(0xFFFCE4DF),
        Color(0xFFF3D5D2),
      ],
      stops: const [0.0, 0.40, 0.68, 0.80],
    );

    // Warm spring sun glow.
    final sun = Offset(w * .28, horizon - unit * .14);
    final halo = Rect.fromCircle(center: sun, radius: unit * .44);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xAAFFE3C4), Color(0x00FCE4DF)],
        ).createShader(halo),
    );
    canvas.drawCircle(sun, unit * .05, paint..color = const Color(0xFFFFFBF2));

    // Gentle distant spring hills.
    _drawRidge(
      canvas,
      w,
      unit,
      [.17, .15, .13, .11, .09, .10, .12, .09, .07, .09, .13, .15],
      const Color(0xFFDDC6C6),
      horizon,
      random,
      bottomAlpha: .20,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.09, .075, .055, .04, .03, .045, .06, .08, .06, .07],
      const Color(0xFFC4B0B2),
      horizon,
      random,
      bottomAlpha: .28,
    );

    // Soft rose-tinted garden pond / lawn below.
    _wash(
      canvas,
      Rect.fromLTRB(0, horizon, w, h),
      const [
        Color(0xFFF2DFDB),
        Color(0xFFE7CFCB),
        Color(0xFFD7BBB8),
        Color(0xFFC5A8A6),
      ],
    );

    // Delicate cherry bough sweeping in from the right edge.
    final boughBaseY = horizon - unit * .02;
    final branch = Paint()
      ..color = const Color(0xFF755D5B)
      ..strokeWidth = math.max(2.2, unit * .009)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final mainPath = Path()
      ..moveTo(w + 6, boughBaseY - unit * .06)
      ..quadraticBezierTo(
          w * .82, boughBaseY - unit * .03, w * .62, boughBaseY + unit * .01);
    canvas.drawPath(mainPath, branch);

    final twig = Path()
      ..moveTo(w * .84, boughBaseY - unit * .035)
      ..quadraticBezierTo(
          w * .77, boughBaseY - unit * .09, w * .70, boughBaseY - unit * .11);
    canvas.drawPath(twig, branch..strokeWidth = math.max(1.4, unit * .005));

    // Soft blossom clusters along the bough.
    const clusters = [
      (0.95, -0.055, 0.046),
      (0.88, -0.040, 0.052),
      (0.80, -0.068, 0.044),
      (0.73, -0.095, 0.040),
      (0.74, -0.012, 0.046),
      (0.66, 0.008, 0.036),
    ];
    for (final (rx, ry, rr) in clusters) {
      final center = Offset(w * rx, boughBaseY + unit * ry);
      final r = unit * rr;
      canvas.drawCircle(
        center,
        r,
        paint..color = const Color(0xFFFAD3D8).withValues(alpha: 0.78),
      );
      canvas.drawCircle(
        center + Offset(-r * .28, -r * .22),
        r * .68,
        paint..color = const Color(0xFFFFECEE).withValues(alpha: 0.82),
      );
    }
  }

  @override
  bool shouldRepaint(_StillCherryBreeze oldDelegate) => false;
}

class _CherryBreezeDetails extends CustomPainter {
  _CherryBreezeDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _petals = _wavelets(26, 223);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final a = _turn * tide.value;
    final paint = Paint();

    // Soft pink sakura petals gliding lazily on the breeze in the lower half.
    for (final p in _petals) {
      final progress = (tide.value * (1.2 + p.width * .6) + p.phase / _turn) % 1;
      final x = w * (1.08 - 1.16 * progress) +
          unit * .03 * math.sin(a * 4 + p.phase);
      final y = h * (0.52 + 0.44 * ((p.depth + progress * .55) % 1)) +
          unit * .015 * math.cos(a * 5 + p.phase);
      final angle = a * 2 + p.phase + 0.6 * math.sin(a * 4 + p.phase);
      final r = 2.4 + p.width * 2.4;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      final petal = Path()
        ..moveTo(0, -r)
        ..quadraticBezierTo(r * .85, -r * .2, 0, r)
        ..quadraticBezierTo(-r * .85, -r * .2, 0, -r)
        ..close();
      paint.color = (p.width > 0.5
              ? const Color(0xFFFFF0F2)
              : const Color(0xFFF6C2CA))
          .withValues(alpha: 0.55 + 0.30 * math.sin(a * 3 + p.phase).abs());
      canvas.drawPath(petal, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CherryBreezeDetails oldDelegate) =>
      tide != oldDelegate.tide;
}

// ============================================================================
// 7. 秋日麦浪 (Golden Wheat)
// ============================================================================

class _StillWheatField extends CustomPainter {
  const _StillWheatField();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .67;
    final random = math.Random(241);
    final paint = Paint();

    // Warm honey-cream autumn afternoon sky.
    _wash(
      canvas,
      Offset.zero & size,
      const [
        Color(0xFFFFFDF8),
        Color(0xFFFFF6E4),
        Color(0xFFFCE2BA),
        Color(0xFFF0C990),
      ],
      stops: const [0.0, 0.38, 0.64, 0.76],
    );

    // Low golden sun.
    final sun = Offset(w * .72, horizon - unit * .10);
    final halo = Rect.fromCircle(center: sun, radius: unit * .46);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xCCFFD38A), Color(0x00FCE2BA)],
        ).createShader(halo),
    );
    canvas.drawCircle(sun, unit * .062, paint..color = const Color(0xFFFFFBF0));

    // Rolling warm amber hills.
    _drawRidge(
      canvas,
      w,
      unit,
      [.14, .12, .09, .08, .11, .13, .10, .07, .06, .08, .10],
      const Color(0xFFD9AE76),
      horizon,
      random,
      bottomAlpha: .35,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.06, .08, .07, .04, .02, .03, .05, .07, .06],
      const Color(0xFFC8995C),
      horizon + unit * .02,
      random,
      bottomAlpha: .45,
    );

    // Golden wheat meadow below.
    _wash(
      canvas,
      Rect.fromLTRB(0, horizon, w, h),
      const [
        Color(0xFFE9C380),
        Color(0xFFDCAD64),
        Color(0xFFC8964D),
        Color(0xFFB17F3C),
      ],
    );
  }

  @override
  bool shouldRepaint(_StillWheatField oldDelegate) => false;
}

class _WheatFieldDetails extends CustomPainter {
  _WheatFieldDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _seeds = _wavelets(20, 257);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final a = _turn * tide.value;
    final stemPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final headPaint = Paint();

    // Two rows of swaying golden wheat stalks along the lower foreground.
    for (final (rowBaseY, count, heightScale, color) in const [
      (0.86, 26, 0.14, Color(0xFFD9A85B)),
      (0.98, 30, 0.18, Color(0xFFBD8A3E)),
    ]) {
      for (var i = 0; i < count; i++) {
        final t = (i + 0.5) / count;
        final baseX = w * (-0.04 + 1.08 * t);
        final baseY = h * rowBaseY + unit * 0.02 * math.sin(i * 1.7);
        final stalkH = unit * heightScale * (0.82 + 0.30 * math.sin(i * 2.3).abs());
        final sway = unit *
            0.045 *
            math.sin(a * 6 - t * 5.2 + rowBaseY * 4);
        final tipX = baseX + sway;
        final tipY = baseY - stalkH;

        final path = Path()
          ..moveTo(baseX, baseY)
          ..quadraticBezierTo(
            baseX + sway * 0.35,
            baseY - stalkH * 0.55,
            tipX,
            tipY,
          );
        stemPaint
          ..color = color.withValues(alpha: 0.72)
          ..strokeWidth = 1.2;
        canvas.drawPath(path, stemPaint);

        // Soft wheat ear at the tip.
        canvas.save();
        canvas.translate(tipX, tipY);
        canvas.rotate(math.atan2(sway, stalkH) * 0.7);
        headPaint.color = const Color(0xFFF6D899).withValues(alpha: 0.78);
        canvas.drawOval(
          const Rect.fromLTRB(-2.2, -9, 2.2, 3),
          headPaint,
        );
        canvas.restore();
      }
    }

    // Floating warm sunlit pollen / seeds strictly in the lower half.
    final motePaint = Paint();
    for (final s in _seeds) {
      final progress = (tide.value * 0.9 + s.phase / _turn) % 1;
      final x = w * progress + unit * 0.02 * math.sin(a * 3 + s.phase);
      final y = h * (0.56 + 0.36 * s.depth) +
          unit * 0.015 * math.cos(a * 4 + s.phase);
      final alpha = 0.20 + 0.34 * (0.5 + 0.5 * math.sin(a * 5 + s.phase));
      motePaint.color = const Color(0xFFFFF4D1).withValues(alpha: alpha);
      canvas.drawCircle(Offset(x, y), 1.3 + s.width * 1.4, motePaint);
    }
  }

  @override
  bool shouldRepaint(_WheatFieldDetails oldDelegate) =>
      tide != oldDelegate.tide;
}

// ============================================================================
// 8. 晨露花野 (Morning Meadow)
// ============================================================================

class _StillMorningMeadow extends CustomPainter {
  const _StillMorningMeadow();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .68;
    final random = math.Random(271);
    final paint = Paint();

    // Fresh buttercream-to-mint morning sky.
    _wash(
      canvas,
      Offset.zero & size,
      const [
        Color(0xFFFCFDF9),
        Color(0xFFF7FBF2),
        Color(0xFFE8F2E2),
        Color(0xFFD5E6CF),
      ],
      stops: const [0.0, 0.38, 0.65, 0.78],
    );

    // Gentle morning sun.
    final sun = Offset(w * .74, horizon - unit * .14);
    final halo = Rect.fromCircle(center: sun, radius: unit * .38);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xAAFFF0B8), Color(0x00E8F2E2)],
        ).createShader(halo),
    );
    canvas.drawCircle(sun, unit * .048, paint..color = const Color(0xFFFFFDF0));

    // Soft pastel sage hills.
    _drawRidge(
      canvas,
      w,
      unit,
      [.16, .14, .12, .10, .09, .11, .13, .11, .08, .09, .12],
      const Color(0xFFBBD1B7),
      horizon,
      random,
      bottomAlpha: .25,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.09, .07, .05, .04, .05, .07, .08, .06, .04, .05],
      const Color(0xFF9AB999),
      horizon + unit * .02,
      random,
      bottomAlpha: .35,
    );

    // Sunlit green meadow.
    _wash(
      canvas,
      Rect.fromLTRB(0, horizon, w, h),
      const [
        Color(0xFFC8DCBE),
        Color(0xFFAEC8A4),
        Color(0xFF93B389),
        Color(0xFF7FA076),
      ],
    );

    // Scattered warm wildflowers across the meadow.
    const flowerPalette = [
      Color(0xFFFFF6D6),
      Color(0xFFFFE09E),
      Color(0xFFFAD2CC),
      Color(0xFFFFFFFF),
    ];
    for (var i = 0; i < 42; i++) {
      final t = random.nextDouble();
      final x = w * (0.04 + 0.92 * random.nextDouble());
      final y = horizon + (h - horizon) * (0.12 + 0.82 * t);
      final r = 1.6 + t * 2.2;
      paint.color =
          flowerPalette[i % flowerPalette.length].withValues(alpha: 0.72 + 0.22 * t);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  @override
  bool shouldRepaint(_StillMorningMeadow oldDelegate) => false;
}

class _MorningMeadowDetails extends CustomPainter {
  _MorningMeadowDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _spores = _wavelets(22, 283);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final a = _turn * tide.value;
    final paint = Paint();

    // Soft sunlit morning pollen / dew sparkles floating over the meadow.
    for (final s in _spores) {
      final x = w * (.5 + s.x * .9) + unit * .03 * math.sin(a * 3 + s.phase);
      final y = h * (.56 + .38 * s.depth) +
          unit * .018 * math.cos(a * 4 + s.phase);
      final glow = 0.5 + 0.5 * math.sin(a * 6 + s.phase);
      paint.color = const Color(0xFFFFF9DC).withValues(alpha: 0.18 + 0.36 * glow);
      canvas.drawCircle(Offset(x, y), 1.4 + s.width * 1.8, paint);
    }

    // Two tiny warm butterflies bobbing gently in the lower meadow.
    for (final (baseX, baseY, phase, color) in const [
      (0.32, 0.76, 0.5, Color(0xFFFFF3C7)),
      (0.66, 0.82, 2.7, Color(0xFFFFE1D6)),
    ]) {
      final bx = w * baseX + unit * 0.09 * math.sin(a * 2 + phase);
      final by = h * baseY + unit * 0.03 * math.sin(a * 5 + phase);
      final flap = 0.35 + 0.65 * math.sin(a * 36 + phase).abs();
      canvas.save();
      canvas.translate(bx, by);
      paint.color = color.withValues(alpha: 0.82);
      canvas.drawOval(Rect.fromLTRB(-5.5 * flap, -3.5, 0, 2.5), paint);
      canvas.drawOval(Rect.fromLTRB(0, -3.5, 5.5 * flap, 2.5), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MorningMeadowDetails oldDelegate) =>
      tide != oldDelegate.tide;
}

// ============================================================================
// 9. 暖灯雨窗 (Cozy Rainy Window)
// ============================================================================

class _StillRainyWindow extends CustomPainter {
  const _StillRainyWindow();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);

    // Warm misty parchment top fading into cozy rainy dusk glass below.
    _wash(
      canvas,
      Offset.zero & size,
      const [
        Color(0xFFF8F5F0),
        Color(0xFFF0EAE1),
        Color(0xFFDAD4CC),
        Color(0xFFB5B2B1),
        Color(0xFF838C96),
      ],
      stops: const [0.0, 0.36, 0.56, 0.74, 1.0],
    );

    // Soft warm out-of-focus bokeh lights glowing through the rainy window.
    const bokehLights = [
      (0.20, 0.74, 0.13, Color(0x66FFD28C)),
      (0.36, 0.82, 0.10, Color(0x55FFB88C)),
      (0.56, 0.72, 0.15, Color(0x55FFE0A8)),
      (0.76, 0.79, 0.12, Color(0x66FFCA84)),
      (0.86, 0.88, 0.09, Color(0x48F8B8A0)),
      (0.14, 0.89, 0.09, Color(0x44FFE5B8)),
    ];
    for (final (rx, ry, rr, color) in bokehLights) {
      final rect =
          Rect.fromCircle(center: Offset(w * rx, h * ry), radius: unit * rr);
      canvas.drawOval(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }

    // Subtle warm indoor lamp reflection along the lower-left edge.
    final indoorGlow = Rect.fromCircle(
      center: Offset(w * 0.12, h * 0.94),
      radius: unit * 0.55,
    );
    canvas.drawOval(
      indoorGlow,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x44FFE0A8), Color(0x00FFE0A8)],
        ).createShader(indoorGlow),
    );
  }

  @override
  bool shouldRepaint(_StillRainyWindow oldDelegate) => false;
}

class _RainyWindowDetails extends CustomPainter {
  _RainyWindowDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _streaks = _wavelets(34, 307);
  static final _drops = _wavelets(12, 313);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final a = _turn * tide.value;

    // Gently breathing warm bokeh highlight in the lower window.
    final pulse = 0.5 + 0.5 * math.sin(a * 4);
    final warmOrb = Rect.fromCircle(
      center: Offset(w * 0.56, h * 0.72),
      radius: unit * (0.14 + 0.03 * pulse),
    );
    canvas.drawOval(
      warmOrb,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFDDA0).withValues(alpha: 0.16 + 0.12 * pulse),
            const Color(0x00FFDDA0),
          ],
        ).createShader(warmOrb),
    );

    // Fine diagonal rain streaks strictly below y = 0.50 * h.
    final streakPaint = Paint()..strokeCap = StrokeCap.round;
    for (final s in _streaks) {
      final fall = (tide.value * (12 + s.width * 6) + s.phase / _turn) % 1;
      final startY = h * (0.50 + 0.48 * fall);
      final startX = w * (.5 + s.x * .98) - (fall * 14);
      final len = 10 + s.width * 14;
      streakPaint
        ..color = const Color(0xFFFFFAF2)
            .withValues(alpha: (0.10 + 0.14 * s.width) * (1 - (fall - 0.5).abs()))
        ..strokeWidth = 0.65;
      canvas.drawLine(
        Offset(startX, startY),
        Offset(startX - len * 0.18, startY + len),
        streakPaint,
      );
    }

    // Slow glistening raindrops trickling down the glass pane.
    final dropPaint = Paint();
    for (final d in _drops) {
      final slide = (tide.value * (1.8 + d.width * 1.1) + d.phase / _turn) % 1;
      final x = w * (.5 + d.x * .86) + math.sin(slide * 14 + d.phase) * 1.6;
      final y = h * (0.54 + 0.42 * slide);
      final r = 1.6 + d.width * 1.8;
      dropPaint.color = const Color(0xFFFFF8EC).withValues(alpha: 0.34);
      canvas.drawCircle(Offset(x, y), r, dropPaint);
      dropPaint.color = Colors.white.withValues(alpha: 0.55);
      canvas.drawCircle(Offset(x - r * 0.25, y - r * 0.25), r * 0.38, dropPaint);
    }
  }

  @override
  bool shouldRepaint(_RainyWindowDetails oldDelegate) =>
      tide != oldDelegate.tide;
}

// ============================================================================
// 10. 雪夜暖屋 (Snowy Cabin - Dark Warm)
// ============================================================================

class _StillSnowyCabin extends CustomPainter {
  const _StillSnowyCabin();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .69;
    final random = math.Random(331);
    final paint = Paint();

    // Cozy winter twilight-to-deep-indigo sky.
    _wash(
      canvas,
      Offset.zero & size,
      const [
        Color(0xFF192536),
        Color(0xFF22344A),
        Color(0xFF2D445E),
        Color(0xFF3C5773),
      ],
      stops: const [0.0, 0.35, 0.62, 0.74],
    );

    // Subtle winter stars.
    for (var i = 0; i < 36; i++) {
      final x = w * random.nextDouble();
      final y = horizon * (0.05 + 0.62 * random.nextDouble());
      paint.color = const Color(0xFFEAF2FA)
          .withValues(alpha: 0.14 + random.nextDouble() * 0.26);
      canvas.drawCircle(Offset(x, y), 0.55 + random.nextDouble() * 0.85, paint);
    }

    // Snow-dusted pine ridges.
    _drawRidge(
      canvas,
      w,
      unit,
      [.20, .18, .15, .13, .16, .12, .09, .11, .14, .17, .15],
      const Color(0xFF324A63),
      horizon,
      random,
      bottomAlpha: .45,
    );
    _drawRidge(
      canvas,
      w,
      unit,
      [.10, .08, .06, .05, .04, .06, .08, .07, .09],
      const Color(0xFF263B50),
      horizon,
      random,
      bottomAlpha: .55,
    );

    // Soft moonlit snowy slope below.
    _wash(
      canvas,
      Rect.fromLTRB(0, horizon, w, h),
      const [
        Color(0xFF8EA7BF),
        Color(0xFF6B859F),
        Color(0xFF4C657E),
        Color(0xFF364D64),
      ],
    );

    // Curved foreground snowdrift.
    final drift = Path()
      ..moveTo(0, horizon + unit * .10)
      ..quadraticBezierTo(
          w * .45, horizon + unit * .02, w, horizon + unit * .12)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      drift,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF9EB5CA), Color(0xFF465E75)],
        ).createShader(Rect.fromLTRB(0, horizon, w, h)),
    );

    // Cozy timber cabin nestled on the snowy slope.
    final cabinPos = Offset(w * .68, horizon + unit * .095);
    final s = unit / 390;
    canvas.save();
    canvas.translate(cabinPos.dx, cabinPos.dy);
    canvas.scale(s);

    // Warm golden light spilled onto the snow in front of the window.
    const snowGlow = Rect.fromLTRB(-28, -2, 28, 22);
    canvas.drawOval(
      snowGlow,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x66FFD280), Color(0x00FFD280)],
        ).createShader(snowGlow),
    );

    // Chimney.
    canvas.drawRect(
      const Rect.fromLTRB(8, -32, 13.5, -18),
      paint..color = const Color(0xFF2B3542),
    );
    // Cabin body.
    canvas.drawRect(
      const Rect.fromLTRB(-16, -18, 16, 2),
      paint..color = const Color(0xFF2F3A48),
    );
    // Pitched snowy roof.
    final roof = Path()
      ..moveTo(-21, -16)
      ..lineTo(0, -32)
      ..lineTo(21, -16)
      ..close();
    canvas.drawPath(roof, paint..color = const Color(0xFFDCE7F2));
    // Glowing warm amber window + mullions.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-6.5, -12.5, 6.5, -3.5),
        const Radius.circular(1.5),
      ),
      paint..color = const Color(0xFFFFD98A),
    );
    final mullion = Paint()
      ..color = const Color(0xFF6B4C2A)
      ..strokeWidth = 0.9;
    canvas.drawLine(const Offset(0, -12.5), const Offset(0, -3.5), mullion);
    canvas.drawLine(const Offset(-6.5, -8), const Offset(6.5, -8), mullion);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StillSnowyCabin oldDelegate) => false;
}

class _SnowyCabinDetails extends CustomPainter {
  _SnowyCabinDetails(this.tide) : super(repaint: tide);
  final Animation<double> tide;
  static final _flakes = _wavelets(32, 349);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = math.min(w, h * .65);
    final horizon = h * .69;
    final a = _turn * tide.value;
    final s = unit / 390;

    // Warm breathing hearth glow around the cabin window.
    final cabinPos = Offset(w * .68, horizon + unit * .095);
    final hearth = 0.5 + 0.5 * math.sin(a * 11);
    final glowCenter = cabinPos + Offset(0, -8 * s);
    final glowRect =
        Rect.fromCircle(center: glowCenter, radius: unit * (0.11 + 0.025 * hearth));
    canvas.drawOval(
      glowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFD584).withValues(alpha: 0.30 + 0.16 * hearth),
            const Color(0x00FFD584),
          ],
        ).createShader(glowRect),
    );

    // Gentle curling chimney smoke puffs (stay strictly below y = 0.56 * h).
    final smokePaint = Paint();
    for (var i = 0; i < 4; i++) {
      final rise = (tide.value * 3.0 + i * 0.25) % 1;
      final sx = cabinPos.dx + 10.5 * s + rise * unit * 0.045 +
          math.sin(rise * 5 + i) * 3.0;
      final sy = cabinPos.dy - 33 * s - rise * unit * 0.11;
      final sr = (3.0 + rise * 7.5) * s;
      smokePaint.color = const Color(0xFFE3EDF7)
          .withValues(alpha: (1 - rise) * 0.22);
      canvas.drawCircle(Offset(sx, sy), sr, smokePaint);
    }

    // Soft falling snowflakes drifting in the lower half (y >= 0.50 * h).
    final snowPaint = Paint();
    for (final f in _flakes) {
      final fall = (tide.value * (1.8 + f.width * 1.4) + f.phase / _turn) % 1;
      final x = w * (.5 + f.x * .96) +
          unit * .022 * math.sin(a * 4 + f.phase + fall * 4);
      final y = h * (0.50 + 0.48 * fall);
      final r = 1.0 + f.width * 1.7;
      snowPaint.color = const Color(0xFFF3F8FD)
          .withValues(alpha: (0.28 + 0.42 * f.width) * (1 - 0.35 * fall));
      canvas.drawCircle(Offset(x, y), r, snowPaint);
    }
  }

  @override
  bool shouldRepaint(_SnowyCabinDetails oldDelegate) =>
      tide != oldDelegate.tide;
}
