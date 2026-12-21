import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The still landscape is cached separately. A tick only repaints the small
/// moving details; it does not rebuild the journal or redraw the ridgelines.
class LakeBackdrop extends StatefulWidget {
  const LakeBackdrop({super.key});

  @override
  State<LakeBackdrop> createState() => _LakeBackdropState();
}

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
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: Stack(fit: StackFit.expand, children: [
            const RepaintBoundary(
                child: CustomPaint(painter: _StillLake(), isComplex: true)),
            RepaintBoundary(
                child: CustomPaint(
                    painter: _LakeDetails(_tide), willChange: true)),
          ]),
        ),
      );
}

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
    void wash(Rect area, List<Color> colors) {
      paint.shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: colors)
          .createShader(area);
      canvas.drawRect(area, paint);
      paint.shader = null;
    }

    wash(Offset.zero & size, const [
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
    void ridge(List<double> heights, Color color, double base) {
      final path = Path()..moveTo(0, base);
      var noise = 0.0;
      for (var i = 0; i <= 420; i++) {
        final x = i / 420;
        final t = x * (heights.length - 1);
        final n = math.min(t.floor(), heights.length - 2);
        final f = (1 - math.cos((t - n) * math.pi)) / 2;
        noise = noise * .78 + (random.nextDouble() - .5) * .005;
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
                    colors: [color, color.withValues(alpha: .18)])
                .createShader(path.getBounds()));
    }

    ridge([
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
    ], const Color(0xffbebdb2), horizon);
    ridge([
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
    ], const Color(0xff8ba8a9), horizon);
    ridge([.08, .091, .056, .038, .008, -.01, -.02, 0, .02, .037, .065, .075],
        const Color(0xff668e95), horizon);
    wash(Rect.fromLTRB(0, horizon, w, h), const [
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

const _turn = 2 * math.pi;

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
