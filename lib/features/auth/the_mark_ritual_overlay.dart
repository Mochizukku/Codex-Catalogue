import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../../core/theme/codex_tokens.dart';
import '../../widgets/codex_ambient_shell.dart';

/// Holds persistent pre-baked geometry & GPU layer textures for the Sign Up
/// ("The Mark") and Sign In ("Sanctum Awakening") rituals so playing either
/// transition incurs zero frame-0 construction lag.
abstract final class RitualAnimationCache {
  static _MarkSvgGeometry? _markGeometry;
  static _SanctumSvgGeometry? _sanctumGeometry;
  static bool _warmUpScheduled = false;

  static _MarkSvgGeometry _getMarkGeometry() =>
      _markGeometry ??= _MarkSvgGeometry();

  static _SanctumSvgGeometry _getSanctumGeometry() =>
      _sanctumGeometry ??= _SanctumSvgGeometry();

  /// Synchronously builds and GPU-bakes both ritual geometries if not cached.
  static void warmUp() {
    _getMarkGeometry();
    _getSanctumGeometry();
  }

  /// Schedules non-blocking post-frame warm-up so AuthScreen pre-renders ritual
  /// layers while the user enters credentials.
  static void ensureWarmedUp() {
    if ((_markGeometry != null && _sanctumGeometry != null) ||
        _warmUpScheduled) {
      return;
    }
    _warmUpScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _warmUpScheduled = false;
      warmUp();
    });
  }

  /// Releases cached GPU textures (used for tests or memory pressure).
  static void clear() {
    _warmUpScheduled = false;
    _markGeometry?.dispose();
    _markGeometry = null;
    _sanctumGeometry?.dispose();
    _sanctumGeometry = null;
  }
}

/// Plays the full-screen crimson "Mark of Codex Catalogue" SVG line-drawing
/// ritual after Sign Up succeeds, blooming bright across the screen before
/// dissolving seamlessly onto the Sign In view.
void showTheMarkRitualTransition(
  BuildContext context, {
  required VoidCallback onSwitchToSignIn,
}) {
  _showRitualOverlay(
    context,
    duration: const Duration(milliseconds: 3000),
    peakThreshold: 0.86,
    onPeak: onSwitchToSignIn,
    painterBuilder: (controller, _) => _TheMarkRitualPainter(
      progress: controller,
      geometry: RitualAnimationCache._getMarkGeometry(),
    ),
  );
}

/// Plays the Sanctum Awakening violet-and-gold astrolabe portal transition
/// after Sign In succeeds, brightening the viewport before dissolving
/// seamlessly onto the Dashboard.
void showSanctumAwakeningTransition(
  BuildContext context, {
  required VoidCallback onEnterDashboard,
}) {
  _showRitualOverlay(
    context,
    duration: const Duration(milliseconds: 2600),
    peakThreshold: 0.85,
    onPeak: onEnterDashboard,
    painterBuilder: (controller, _) => _SanctumAwakeningPainter(
      progress: controller,
      geometry: RitualAnimationCache._getSanctumGeometry(),
    ),
  );
}

void _showRitualOverlay(
  BuildContext context, {
  required Duration duration,
  required double peakThreshold,
  required VoidCallback onPeak,
  required CustomPainter Function(
    AnimationController controller,
    List<VoidCallback> disposeCallbacks,
  )
  painterBuilder,
}) {
  if (CodexRenderModeScope.isSafeMode(context) ||
      CodexRenderModeScope.isPerformanceMode(context)) {
    onPeak();
    return;
  }

  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    onPeak();
    return;
  }

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _FullscreenRitualHost(
      duration: duration,
      peakThreshold: peakThreshold,
      onPeak: onPeak,
      painterBuilder: painterBuilder,
      onFinished: () {
        if (entry.mounted) {
          entry.remove();
        }
        entry.dispose();
      },
    ),
  );
  overlay.insert(entry);
}

class _FullscreenRitualHost extends StatefulWidget {
  const _FullscreenRitualHost({
    required this.duration,
    required this.peakThreshold,
    required this.onPeak,
    required this.painterBuilder,
    required this.onFinished,
  });

  final Duration duration;
  final double peakThreshold;
  final VoidCallback onPeak;
  final CustomPainter Function(
    AnimationController controller,
    List<VoidCallback> disposeCallbacks,
  )
  painterBuilder;
  final VoidCallback onFinished;

  @override
  State<_FullscreenRitualHost> createState() => _FullscreenRitualHostState();
}

class _FullscreenRitualHostState extends State<_FullscreenRitualHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CustomPainter _painter;
  final List<VoidCallback> _disposeCallbacks = [];
  bool _triggeredPeak = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addListener(_onTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_finished) {
          _finished = true;
          widget.onFinished();
        }
      });
    _painter = widget.painterBuilder(_controller, _disposeCallbacks);
    _controller.forward();
  }

  void _onTick() {
    if (!_triggeredPeak && _controller.value >= widget.peakThreshold) {
      _triggeredPeak = true;
      widget.onPeak();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    for (final cb in _disposeCallbacks) {
      cb();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: AbsorbPointer(
        child: RepaintBoundary(
          child: CustomPaint(painter: _painter, size: Size.infinite),
        ),
      ),
    );
  }
}

class _TimedPath {
  _TimedPath(
    this.path, {
    required this.start,
    required this.end,
    required this.width,
    required this.color,
    this.opacity = 1.0,
    this.glowAlpha = 0.24,
  });

  final Path path;
  final double start;
  final double end;
  final double width;
  final Color color;
  final double opacity;
  final double glowAlpha;
  late final List<ui.PathMetric> metrics = path.computeMetrics().toList();
}

Path _buildPolygonPath(List<Offset> pts) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length; i++) {
    p.lineTo(pts[i].dx, pts[i].dy);
  }
  return p..close();
}

Path _buildPolylinePath(List<Offset> pts) {
  final p = Path()..moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length; i++) {
    p.lineTo(pts[i].dx, pts[i].dy);
  }
  return p;
}

Path _buildDashedCirclePath(
  Offset center,
  double radius,
  double dashLength,
  double gapLength,
) {
  final source = Path()
    ..addOval(Rect.fromCircle(center: center, radius: radius));
  final dashed = Path();
  final step = dashLength + gapLength;
  for (final metric in source.computeMetrics()) {
    for (var dist = 0.0; dist < metric.length; dist += step) {
      final end = math.min(dist + dashLength, metric.length);
      dashed.addPath(metric.extractPath(dist, end), Offset.zero);
    }
  }
  return dashed;
}

class _GlyphOnRing {
  _GlyphOnRing(this.painter, this.position, this.angle);

  final TextPainter painter;
  final Offset position;
  final double angle;
}

class _MarkSvgGeometry {
  _MarkSvgGeometry() {
    _buildPaths();
    _buildRunes();
  }

  static const _center = Offset(340, 340);
  static const _crimsonBright = Color(0xFFEF4444);
  static const _crimsonCore = Color(0xFFDC2626);
  static const _crimsonMid = Color(0xFFB91C1C);
  static const _crimsonDark = Color(0xFF7F1D1D);
  static const _crimsonHighlight = Color(0xFFFCA5A5);

  final List<_TimedPath> strokePaths = [];
  final List<Path> diamondFills = [];
  final List<Offset> spearDots = [];
  final List<Offset> vertexNodes = [];
  final List<_GlyphOnRing> ringRunes = [];
  final List<_GlyphOnRing> arcGlyphs = [];

  late final Path outerSealCircle;
  late final Path innerOccluderCircle;
  late final Path eyeOuterPath;

  void _buildPaths() {
    outerSealCircle = Path()
      ..addOval(Rect.fromCircle(center: _center, radius: 334));
    innerOccluderCircle = Path()
      ..addOval(Rect.fromCircle(center: _center, radius: 130));
    eyeOuterPath = Path()
      ..moveTo(236, 340)
      ..quadraticBezierTo(340, 252, 444, 340)
      ..quadraticBezierTo(340, 428, 236, 340)
      ..close();

    strokePaths.add(
      _TimedPath(
        outerSealCircle,
        start: 0.04,
        end: 0.28,
        width: 3.0,
        color: _crimsonCore,
      ),
    );
    strokePaths.add(
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: _center, radius: 300)),
        start: 0.08,
        end: 0.32,
        width: 2.0,
        color: _crimsonCore,
      ),
    );

    diamondFills.addAll([
      _polyPath(const [
        Offset(23, 331),
        Offset(32, 340),
        Offset(23, 349),
        Offset(14, 340),
      ]),
      _polyPath(const [
        Offset(657, 331),
        Offset(666, 340),
        Offset(657, 349),
        Offset(648, 340),
      ]),
    ]);

    final hexSpecs = [
      (
        pts: const [Offset(340, 70), Offset(573.8, 475), Offset(106.2, 475)],
        start: 0.18,
        end: 0.44,
        w: 2.5,
        c: _crimsonCore,
      ),
      (
        pts: const [Offset(340, 610), Offset(573.8, 205), Offset(106.2, 205)],
        start: 0.22,
        end: 0.48,
        w: 2.5,
        c: _crimsonBright,
      ),
      (
        pts: const [Offset(340, 118), Offset(532.3, 451), Offset(147.7, 451)],
        start: 0.26,
        end: 0.48,
        w: 1.2,
        c: _crimsonDark,
      ),
      (
        pts: const [Offset(340, 562), Offset(532.3, 229), Offset(147.7, 229)],
        start: 0.28,
        end: 0.50,
        w: 1.2,
        c: _crimsonDark,
      ),
      (
        pts: const [Offset(340, 166), Offset(484, 415), Offset(196, 415)],
        start: 0.30,
        end: 0.52,
        w: 1.2,
        c: _crimsonMid,
      ),
      (
        pts: const [Offset(340, 514), Offset(484, 265), Offset(196, 265)],
        start: 0.32,
        end: 0.54,
        w: 1.2,
        c: _crimsonMid,
      ),
    ];
    for (final h in hexSpecs) {
      strokePaths.add(
        _TimedPath(
          _polyPath(h.pts),
          start: h.start,
          end: h.end,
          width: h.w,
          color: h.c,
        ),
      );
    }

    const outerNodes = [
      Offset(340, 70),
      Offset(340, 610),
      Offset(573.8, 205),
      Offset(573.8, 475),
      Offset(106.2, 205),
      Offset(106.2, 475),
    ];
    for (var i = 0; i < outerNodes.length; i++) {
      final pt = outerNodes[i];
      vertexNodes.add(pt);
      strokePaths.add(
        _TimedPath(
          Path()..addOval(Rect.fromCircle(center: pt, radius: 10)),
          start: 0.36 + i * 0.02,
          end: 0.54 + i * 0.02,
          width: 2.0,
          color: _crimsonBright,
        ),
      );
    }

    for (var i = 0; i < 6; i++) {
      final deg = 30.0 + i * 60.0;
      final rad = deg * math.pi / 180.0;
      final rotMatrix = Matrix4.identity()
        ..translateByDouble(340.0, 340.0, 0.0, 1.0)
        ..rotateZ(rad)
        ..translateByDouble(-340.0, -340.0, 0.0, 1.0);

      final spearLine = Path()
        ..moveTo(340, 134)
        ..lineTo(340, 174)
        ..moveTo(340, 56)
        ..lineTo(340, 76);
      strokePaths.add(
        _TimedPath(
          spearLine.transform(rotMatrix.storage),
          start: 0.34,
          end: 0.54,
          width: 1.5,
          color: _crimsonMid,
        ),
      );

      final diamond = _polyPath(const [
        Offset(340, 55),
        Offset(346, 63),
        Offset(340, 71),
        Offset(334, 63),
      ]).transform(rotMatrix.storage);
      diamondFills.add(diamond);

      final dotRad = (deg - 90.0) * math.pi / 180.0;
      spearDots.add(
        _center + Offset(math.cos(dotRad), math.sin(dotRad)) * 294.0,
      );

      final spokeRad = (i * 60.0) * math.pi / 180.0;
      final p1 = _center + Offset(math.cos(spokeRad), math.sin(spokeRad)) * 130;
      final p2 = _center + Offset(math.cos(spokeRad), math.sin(spokeRad)) * 156;
      strokePaths.add(
        _TimedPath(
          Path()
            ..moveTo(p1.dx, p1.dy)
            ..lineTo(p2.dx, p2.dy),
          start: 0.38,
          end: 0.56,
          width: 2.0,
          color: _crimsonMid,
        ),
      );
    }

    strokePaths.add(
      _TimedPath(
        eyeOuterPath,
        start: 0.14,
        end: 0.42,
        width: 3.0,
        color: _crimsonBright,
      ),
    );
    strokePaths.add(
      _TimedPath(
        Path()
          ..moveTo(262, 340)
          ..quadraticBezierTo(340, 282, 418, 340)
          ..quadraticBezierTo(340, 398, 262, 340)
          ..close(),
        start: 0.24,
        end: 0.50,
        width: 1.5,
        color: _crimsonDark,
      ),
    );
    strokePaths.add(
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: _center, radius: 38)),
        start: 0.34,
        end: 0.58,
        width: 1.8,
        color: _crimsonHighlight,
      ),
    );
    strokePaths.add(
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: _center, radius: 26)),
        start: 0.38,
        end: 0.60,
        width: 2.0,
        color: _crimsonDark,
      ),
    );

    const eyeRays = [
      (Offset(340, 236), Offset(340, 216)),
      (Offset(340, 444), Offset(340, 464)),
      (Offset(236, 340), Offset(216, 340)),
      (Offset(444, 340), Offset(464, 340)),
      (Offset(268, 278), Offset(256, 266)),
      (Offset(412, 278), Offset(424, 266)),
      (Offset(268, 402), Offset(256, 414)),
      (Offset(412, 402), Offset(424, 414)),
    ];
    for (final r in eyeRays) {
      strokePaths.add(
        _TimedPath(
          Path()
            ..moveTo(r.$1.dx, r.$1.dy)
            ..lineTo(r.$2.dx, r.$2.dy),
          start: 0.42,
          end: 0.62,
          width: 2.0,
          color: _crimsonCore,
        ),
      );
    }
  }

  void _buildRunes() {
    const innerRunes = ['ᛟ', 'ᛉ', 'ᚦ', 'ᛞ', 'ᚷ', 'ᛗ'];
    for (var i = 0; i < innerRunes.length; i++) {
      final rad = (i * 60.0 - 90.0) * math.pi / 180.0;
      final pos = _center + Offset(math.cos(rad), math.sin(rad)) * 228.0;
      final tp = _makeTextPainter(innerRunes[i], 32, _crimsonBright);
      ringRunes.add(_GlyphOnRing(tp, pos, (i * 60.0) * math.pi / 180.0));
    }

    const outerRunes = ['ᚠ', 'ᚨ', 'ᛊ', 'ᛏ', 'ᛈ', 'ᚱ'];
    for (var i = 0; i < outerRunes.length; i++) {
      final deg = 30.0 + i * 60.0;
      final rad = (deg - 90.0) * math.pi / 180.0;
      final pos = _center + Offset(math.cos(rad), math.sin(rad)) * 240.0;
      final tp = _makeTextPainter(outerRunes[i], 28, _crimsonCore);
      ringRunes.add(_GlyphOnRing(tp, pos, deg * math.pi / 180.0));
    }

    const topInscription = 'ᛏᚱᚢᚦ ᛫ ᛁᛋ ᛫ ᚨᛒᛟᚢᛖ ᛫ ᚨᛚᛚ';
    const topSpan = 1.95;
    for (var i = 0; i < topInscription.length; i++) {
      final frac = (i / (topInscription.length - 1)) - 0.5;
      final angle = -math.pi / 2 + frac * topSpan;
      final pos = _center + Offset(math.cos(angle), math.sin(angle)) * 315.0;
      final tp = _makeTextPainter(topInscription[i], 21, _crimsonBright);
      arcGlyphs.add(_GlyphOnRing(tp, pos, angle + math.pi / 2));
    }

    const bottomTitle = 'THE MARK OF CODEX CATALOGUE';
    const bottomSpan = 2.08;
    for (var i = 0; i < bottomTitle.length; i++) {
      final frac = 0.5 - (i / (bottomTitle.length - 1));
      final angle = math.pi / 2 + frac * bottomSpan;
      final pos = _center + Offset(math.cos(angle), math.sin(angle)) * 319.0;
      final tp = TextPainter(
        text: TextSpan(
          text: bottomTitle[i],
          style: CodexTypography.screenTitle(_crimsonBright).copyWith(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            shadows: [
              Shadow(
                color: _crimsonCore.withValues(alpha: 0.9),
                blurRadius: 10,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      arcGlyphs.add(_GlyphOnRing(tp, pos, angle - math.pi / 2));
    }
  }

  TextPainter _makeTextPainter(String ch, double size, Color color) {
    return TextPainter(
      text: TextSpan(
        text: ch,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: FontWeight.w500,
          shadows: [
            Shadow(color: _crimsonCore.withValues(alpha: 0.95), blurRadius: 12),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  static Path _polyPath(List<Offset> pts) {
    final p = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      p.lineTo(pts[i].dx, pts[i].dy);
    }
    return p..close();
  }

  ui.Image? _runeLayerImage;
  ui.Image? _completedSealImage;

  ui.Image get runeLayerImage => _runeLayerImage ??= _bakeRuneLayer();
  ui.Image get completedSealImage =>
      _completedSealImage ??= _bakeCompletedSeal();

  void _drawRunesAndArcs(Canvas canvas) {
    for (final g in ringRunes) {
      canvas.save();
      canvas.translate(g.position.dx, g.position.dy);
      canvas.rotate(g.angle);
      g.painter.paint(
        canvas,
        Offset(-g.painter.width * 0.5, -g.painter.height * 0.5),
      );
      canvas.restore();
    }
    for (final g in arcGlyphs) {
      canvas.save();
      canvas.translate(g.position.dx, g.position.dy);
      canvas.rotate(g.angle);
      g.painter.paint(
        canvas,
        Offset(-g.painter.width * 0.5, -g.painter.height * 0.5),
      );
      canvas.restore();
    }
  }

  ui.Image _bakeRuneLayer() {
    const scale = 2.0;
    const dim = 690;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    _drawRunesAndArcs(canvas);
    final picture = recorder.endRecording();
    final image = picture.toImageSync((dim * scale).toInt(), (dim * scale).toInt());
    picture.dispose();
    return image;
  }

  ui.Image _bakeCompletedSeal() {
    const scale = 2.0;
    const dim = 690;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final crispPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fillPaint = Paint();

    for (final sp in strokePaths) {
      glowPaint
        ..strokeWidth = sp.width + 7.5
        ..color = sp.color.withValues(alpha: 0.28);
      canvas.drawPath(sp.path, glowPaint);
      crispPaint
        ..strokeWidth = sp.width
        ..color = sp.color;
      canvas.drawPath(sp.path, crispPaint);
    }

    fillPaint.color = _crimsonCore;
    for (final d in diamondFills) {
      canvas.drawPath(d, fillPaint);
    }
    for (final pt in vertexNodes) {
      canvas.drawCircle(pt, 3.5, fillPaint);
    }
    for (final pt in spearDots) {
      fillPaint.color = _crimsonBright.withValues(alpha: 0.28);
      canvas.drawCircle(pt, 6.5, fillPaint);
      fillPaint.color = _crimsonCore;
      canvas.drawCircle(pt, 3.0, fillPaint);
    }

    fillPaint.color = _crimsonBright.withValues(alpha: 0.24);
    canvas.drawCircle(_center, 48, fillPaint);
    fillPaint.color = _crimsonCore;
    canvas.drawCircle(_center, 38, fillPaint);
    fillPaint.color = _crimsonHighlight;
    canvas.drawCircle(const Offset(351, 328), 5, fillPaint);

    _drawRunesAndArcs(canvas);

    final picture = recorder.endRecording();
    final image = picture.toImageSync((dim * scale).toInt(), (dim * scale).toInt());
    picture.dispose();
    return image;
  }

  void dispose() {
    _runeLayerImage?.dispose();
    _runeLayerImage = null;
    _completedSealImage?.dispose();
    _completedSealImage = null;
    for (final g in ringRunes) {
      g.painter.dispose();
    }
    for (final g in arcGlyphs) {
      g.painter.dispose();
    }
  }
}

void _drawTimedPaths(
  Canvas canvas,
  List<_TimedPath> paths, {
  required double t,
  required double exitFade,
  required double bloomEased,
  required Color bloomLerpTarget,
  required double bloomLerpStrength,
  required double glowPad,
  required double glowBloomPad,
  required double defaultGlowAlpha,
  required Paint glowPaint,
  required Paint crispPaint,
}) {
  for (final sp in paths) {
    final segT = ((t - sp.start) / (sp.end - sp.start)).clamp(0.0, 1.0);
    if (segT <= 0) continue;

    final Path drawPath;
    if (segT >= 1.0) {
      drawPath = sp.path;
    } else {
      drawPath = Path();
      for (final metric in sp.metrics) {
        drawPath.addPath(
          metric.extractPath(0, metric.length * segT),
          Offset.zero,
        );
      }
    }

    final glowAlpha = defaultGlowAlpha >= 0 ? defaultGlowAlpha : sp.glowAlpha;
    if (glowAlpha > 0) {
      glowPaint
        ..strokeWidth = sp.width + glowPad + bloomEased * glowBloomPad
        ..color = sp.color.withValues(alpha: glowAlpha * exitFade);
      canvas.drawPath(drawPath, glowPaint);
    }

    crispPaint
      ..strokeWidth = sp.width
      ..color = Color.lerp(
        sp.color,
        bloomLerpTarget,
        bloomEased * bloomLerpStrength,
      )!.withValues(alpha: sp.opacity * exitFade);
    canvas.drawPath(drawPath, crispPaint);
  }
}

class _TheMarkRitualPainter extends CustomPainter {
  _TheMarkRitualPainter({required this.progress, required this.geometry})
    : _runeLayer = geometry.runeLayerImage,
      _completedSeal = geometry.completedSealImage,
      super(repaint: progress);

  final Animation<double> progress;
  final _MarkSvgGeometry geometry;
  final ui.Image? _runeLayer;
  final ui.Image? _completedSeal;

  final Paint _fillPaint = Paint();
  final Paint _shaderPaint = Paint();
  final Paint _glowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _crispPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;

  static const _auraStops = [0.0, 0.55, 1.0];
  static const _flashStops = [0.0, 0.30, 0.60, 0.84, 1.0];
  static const _runeLayerSrc = Rect.fromLTWH(0, 0, 1380, 1380);
  static const _runeLayerDst = Rect.fromLTWH(0, 0, 690, 690);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = progress.value;

    // After peak bloom (0.86), hold opaque rose-white briefly while the route
    // swaps beneath, then dissolve cleanly as a single veil with no ghost seal.
    if (t >= 0.86) {
      final dissolveT = ((t - 0.89) / 0.11).clamp(0.0, 1.0);
      final veilAlpha = 1.0 - Curves.easeOutCubic.transform(dissolveT);
      if (veilAlpha > 0.005) {
        _fillPaint
          ..shader = null
          ..color = const Color(0xFFFFE4E6).withValues(alpha: veilAlpha);
        canvas.drawRect(Offset.zero & size, _fillPaint);
      }
      return;
    }

    final enterFade = (t / 0.12).clamp(0.0, 1.0);
    const exitFade = 1.0;

    final bloomT = ((t - 0.62) / 0.24).clamp(0.0, 1.0);
    final bloomEased = Curves.easeInCubic.transform(bloomT);

    _fillPaint
      ..shader = null
      ..color = const Color(0xFF0A0406).withValues(alpha: 0.96 * enterFade);
    canvas.drawRect(Offset.zero & size, _fillPaint);

    final center = Offset(size.width * 0.5, size.height * 0.5);
    final baseSealDiameter = math.min(size.width * 0.82, 420.0);
    final baseScale = baseSealDiameter / 690.0;
    final growthScale = 1.0 + bloomEased * 2.2;

    final auraRadius = (baseSealDiameter * 0.68) * (1.0 + bloomEased * 1.4);
    _shaderPaint.shader = ui.Gradient.radial(
      center,
      auraRadius,
      [
        const Color(0xFFEF4444).withValues(
          alpha: (0.35 * enterFade + 0.45 * bloomEased) * exitFade,
        ),
        const Color(0xFF991B1B).withValues(
          alpha: 0.25 * enterFade * exitFade,
        ),
        Colors.transparent,
      ],
      _auraStops,
    );
    canvas.drawCircle(center, auraRadius, _shaderPaint);
    _shaderPaint.shader = null;

    if (exitFade > 0.01) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(baseScale * growthScale);
      canvas.translate(-340.0, -340.0);

      if (t > 0.12 && bloomEased < 0.85) {
        final discAlpha =
            ((t - 0.12) / 0.20).clamp(0.0, 1.0) * (1.0 - bloomEased) * 0.72;
        _fillPaint.color = const Color(0xFF16090B).withValues(alpha: discAlpha);
        canvas.drawPath(geometry.outerSealCircle, _fillPaint);
        _fillPaint.color = const Color(0xFF0F0F0F).withValues(alpha: discAlpha);
        canvas.drawPath(geometry.innerOccluderCircle, _fillPaint);
      }

      if (t >= 0.70 && _completedSeal != null) {
        if (bloomEased < 0.85) {
          final eyeFade = (1.0 - bloomEased) * 0.85 * exitFade;
          _fillPaint.color = const Color(0xFF2A0A0D).withValues(alpha: eyeFade);
          canvas.drawPath(geometry.eyeOuterPath, _fillPaint);
        }
        _spritePaint.color = Color.fromRGBO(255, 255, 255, exitFade);
        canvas.drawImageRect(
          _completedSeal,
          _runeLayerSrc,
          _runeLayerDst,
          _spritePaint,
        );
        if (bloomEased < 0.85) {
          _fillPaint.color = const Color(0xFF0F0F0F).withValues(
            alpha: exitFade * (1.0 - bloomEased * 0.85),
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: const Offset(340, 340),
              width: 16,
              height: 40,
            ),
            _fillPaint,
          );
        }
      } else {
        _drawTimedPaths(
          canvas,
          geometry.strokePaths,
          t: t,
          exitFade: exitFade,
          bloomEased: bloomEased,
          bloomLerpTarget: const Color(0xFFFCA5A5),
          bloomLerpStrength: 0.65,
          glowPad: 7.5,
          glowBloomPad: 5.0,
          defaultGlowAlpha: 0.28,
          glowPaint: _glowPaint,
          crispPaint: _crispPaint,
        );

        final accentT = ((t - 0.40) / 0.20).clamp(0.0, 1.0) * exitFade;
        if (accentT > 0) {
          _fillPaint.color = const Color(0xFFDC2626).withValues(alpha: accentT);
          for (final d in geometry.diamondFills) {
            canvas.drawPath(d, _fillPaint);
          }
          for (final pt in geometry.vertexNodes) {
            canvas.drawCircle(pt, 3.5, _fillPaint);
          }
          for (final pt in geometry.spearDots) {
            _fillPaint.color = const Color(0xFFEF4444).withValues(
              alpha: 0.28 * accentT,
            );
            canvas.drawCircle(pt, 6.5, _fillPaint);
            _fillPaint.color = const Color(0xFFDC2626).withValues(
              alpha: accentT,
            );
            canvas.drawCircle(pt, 3.0, _fillPaint);
          }
        }

        final eyeT = ((t - 0.38) / 0.26).clamp(0.0, 1.0) * exitFade;
        if (eyeT > 0) {
          _fillPaint.color = const Color(0xFF2A0A0D).withValues(
            alpha: 0.85 * eyeT * (1.0 - bloomEased),
          );
          canvas.drawPath(geometry.eyeOuterPath, _fillPaint);
          _fillPaint.color = const Color(0xFFEF4444).withValues(
            alpha: 0.24 * eyeT,
          );
          canvas.drawCircle(const Offset(340, 340), 48, _fillPaint);
          _fillPaint.color = const Color(0xFFDC2626).withValues(alpha: eyeT);
          canvas.drawCircle(const Offset(340, 340), 38, _fillPaint);
          _fillPaint.color = const Color(0xFF0F0F0F).withValues(
            alpha: eyeT * (1.0 - bloomEased * 0.85),
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: const Offset(340, 340),
              width: 16 * eyeT,
              height: 40,
            ),
            _fillPaint,
          );
          _fillPaint.color = const Color(0xFFFCA5A5).withValues(alpha: eyeT);
          canvas.drawCircle(const Offset(351, 328), 5, _fillPaint);
        }

        final runeT = ((t - 0.46) / 0.24).clamp(0.0, 1.0) * exitFade;
        final runeLayer = _runeLayer;
        if (runeT > 0.05 && runeLayer != null) {
          _spritePaint.color = Color.fromRGBO(255, 255, 255, runeT);
          canvas.drawImageRect(
            runeLayer,
            _runeLayerSrc,
            _runeLayerDst,
            _spritePaint,
          );
        }
      }

      canvas.restore();
    }

    if (bloomEased > 0) {
      final flashRadius = size.longestSide * (0.35 + bloomEased * 1.15);
      final flashAlpha = (bloomEased * exitFade).clamp(0.0, 1.0);
      _shaderPaint.shader = ui.Gradient.radial(
        center,
        flashRadius,
        [
          const Color(0xFFFFF1F2).withValues(alpha: flashAlpha),
          const Color(0xFFFCA5A5).withValues(alpha: flashAlpha * 0.96),
          const Color(0xFFEF4444).withValues(alpha: flashAlpha * 0.88),
          const Color(0xFF991B1B).withValues(alpha: flashAlpha * 0.55),
          Colors.transparent,
        ],
        _flashStops,
      );
      canvas.drawCircle(center, flashRadius, _shaderPaint);
      _shaderPaint.shader = null;
      if (bloomEased > 0.55) {
        final fullCover = ((bloomEased - 0.55) / 0.45).clamp(0.0, 1.0);
        _fillPaint.color = Color.lerp(
          const Color(0xFFEF4444),
          const Color(0xFFFFE4E6),
          fullCover,
        )!.withValues(alpha: fullCover * exitFade);
        canvas.drawRect(Offset.zero & size, _fillPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TheMarkRitualPainter oldDelegate) =>
      oldDelegate.geometry != geometry;
}

class _SanctumSvgGeometry {
  _SanctumSvgGeometry() {
    _buildOuterDial();
    _buildInnerStructure();
    _buildConstellations();
    _buildCore();
    _buildRunes();
  }

  static const center = Offset(190, 190);
  static const gold = Color(0xFFD2A94C);
  static const violet = Color(0xFFA679CF);
  static const violetDeep = Color(0xFF6B3FA0);
  static const rose = Color(0xFFD9467A);
  static const starlight = Color(0xFFF5ECFF);
  static const voidBg = Color(0xFF09060E);

  static const sealLayerScale = 2.0;
  static const sealLayerDim = 380.0;
  static const sealLayerSrc = Rect.fromLTWH(0, 0, 760, 760);
  static const sealLayerDst = Rect.fromLTWH(0, 0, 380, 380);

  final List<_TimedPath> outerDialPaths = [];
  final List<_TimedPath> innerStructurePaths = [];
  final List<_TimedPath> constellationPaths = [];
  final List<_TimedPath> corePaths = [];

  final List<({Path path, Color color, double alpha})> translucentFills = [];
  final List<({Offset pos, Color color})> orbitalDots = [];
  final List<({Offset pos, Color color})> squareNodes = [];
  final List<({Offset pos, double radius, double alpha})> stars = [];
  final List<_GlyphOnRing> ringRunes = [];

  static const axisEndpoints = [Offset(286.7, 122.3), Offset(93.3, 257.7)];

  late final Path octagonPath;

  void _buildOuterDial() {
    // Outer concentric gold rings & triple-layered seal ring (r=174, 159, 150)
    outerDialPaths.addAll([
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 174)),
        start: 0.08,
        end: 0.34,
        width: 0.8,
        color: gold,
        opacity: 0.55,
      ),
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 159)),
        start: 0.11,
        end: 0.36,
        width: 0.6,
        color: gold,
        opacity: 0.35,
      ),
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 150)),
        start: 0.14,
        end: 0.42,
        width: 14.0,
        color: violet,
        opacity: 0.18,
        glowAlpha: 0.0,
      ),
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 150)),
        start: 0.14,
        end: 0.42,
        width: 9.0,
        color: violet,
        opacity: 0.26,
        glowAlpha: 0.0,
      ),
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 150)),
        start: 0.14,
        end: 0.42,
        width: 1.8,
        color: gold,
        opacity: 0.90,
      ),
    ]);

    // 12 alternating orbital nodes on r=150 (35.7° + i*30° from top)
    for (var i = 0; i < 12; i++) {
      final rad = (35.7 + i * 30.0 - 90.0) * math.pi / 180.0;
      final pos = center + Offset(math.cos(rad), math.sin(rad)) * 150.0;
      orbitalDots.add((pos: pos, color: i.isEven ? gold : violet));
    }
  }

  void _buildInnerStructure() {
    // Inner concentric and eccentric solid rings (dashed rings & spokes are GPU-baked)
    innerStructurePaths.addAll([
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 117)),
        start: 0.14,
        end: 0.40,
        width: 2.0,
        color: violet,
        opacity: 0.90,
      ),
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 104)),
        start: 0.18,
        end: 0.44,
        width: 0.7,
        color: gold,
        opacity: 0.45,
      ),
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 62)),
        start: 0.08,
        end: 0.30,
        width: 1.0,
        color: gold,
        opacity: 0.70,
      ),
      _TimedPath(
        Path()..addOval(Rect.fromCircle(center: center, radius: 44)),
        start: 0.06,
        end: 0.26,
        width: 1.2,
        color: violet,
        opacity: 0.80,
      ),
      _TimedPath(
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(206, 178), radius: 72)),
        start: 0.26,
        end: 0.50,
        width: 0.8,
        color: violet,
        opacity: 0.45,
      ),
      _TimedPath(
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(176, 200), radius: 46)),
        start: 0.28,
        end: 0.52,
        width: 0.7,
        color: gold,
        opacity: 0.35,
      ),
    ]);

    // {12/5} Dodecagram star polygon
    const dodecaPts = [
      Offset(294.0, 190.0),
      Offset(99.9, 242.0),
      Offset(242.0, 99.9),
      Offset(190.0, 294.0),
      Offset(138.0, 99.9),
      Offset(280.1, 242.0),
      Offset(86.0, 190.0),
      Offset(280.1, 138.0),
      Offset(138.0, 280.1),
      Offset(190.0, 86.0),
      Offset(242.0, 280.1),
      Offset(99.9, 138.0),
    ];
    innerStructurePaths.add(
      _TimedPath(
        _buildPolygonPath(dodecaPts),
        start: 0.28,
        end: 0.54,
        width: 0.6,
        color: gold,
        opacity: 0.28,
        glowAlpha: 0.12,
      ),
    );

    // 4 rotated squares (2 outer with subtle fills + 2 inner)
    const outerGoldSq = [
      Offset(104.5, 265.4),
      Offset(114.6, 104.5),
      Offset(275.5, 114.6),
      Offset(265.4, 275.5),
    ];
    const outerVioletSq = [
      Offset(76.2, 182.8),
      Offset(197.2, 76.2),
      Offset(303.8, 197.2),
      Offset(182.8, 303.8),
    ];
    const innerGoldSq = [
      Offset(130.0, 137.1),
      Offset(242.9, 130.0),
      Offset(250.0, 242.9),
      Offset(137.1, 250.0),
    ];
    const innerVioletSq = [
      Offset(185.0, 110.2),
      Offset(269.8, 185.0),
      Offset(195.0, 269.8),
      Offset(110.2, 195.0),
    ];

    final outerGoldPath = _buildPolygonPath(outerGoldSq);
    final outerVioletPath = _buildPolygonPath(outerVioletSq);
    translucentFills.addAll([
      (path: outerGoldPath, color: gold, alpha: 0.04),
      (path: outerVioletPath, color: violet, alpha: 0.05),
    ]);

    innerStructurePaths.addAll([
      _TimedPath(
        outerGoldPath,
        start: 0.26,
        end: 0.52,
        width: 1.8,
        color: gold,
        opacity: 0.90,
      ),
      _TimedPath(
        outerVioletPath,
        start: 0.29,
        end: 0.55,
        width: 2.0,
        color: violet,
        opacity: 0.90,
      ),
      _TimedPath(
        _buildPolygonPath(innerGoldSq),
        start: 0.34,
        end: 0.56,
        width: 1.0,
        color: gold,
        opacity: 0.55,
      ),
      _TimedPath(
        _buildPolygonPath(innerVioletSq),
        start: 0.36,
        end: 0.58,
        width: 1.0,
        color: violet,
        opacity: 0.60,
      ),
    ]);

    for (final pt in outerGoldSq) {
      squareNodes.add((pos: pt, color: gold));
    }
    for (final pt in outerVioletSq) {
      squareNodes.add((pos: pt, color: violet));
    }

    // Diagonal pointer axis & triangle
    const pointerTri = [
      Offset(201.5, 206.4),
      Offset(286.7, 122.3),
      Offset(178.5, 173.6),
    ];
    final pointerTriPath = _buildPolygonPath(pointerTri);
    translucentFills.add((path: pointerTriPath, color: gold, alpha: 0.12));

    innerStructurePaths.addAll([
      _TimedPath(
        Path()
          ..moveTo(axisEndpoints[0].dx, axisEndpoints[0].dy)
          ..lineTo(axisEndpoints[1].dx, axisEndpoints[1].dy),
        start: 0.42,
        end: 0.60,
        width: 1.3,
        color: gold,
        opacity: 0.80,
      ),
      _TimedPath(
        pointerTriPath,
        start: 0.44,
        end: 0.62,
        width: 0.7,
        color: gold,
        opacity: 0.60,
      ),
    ]);
  }

  void _buildConstellations() {
    const rawStars = [
      (Offset(202.3, 183.3), true),
      (Offset(199.7, 228.2), false),
      (Offset(113.5, 174.0), false),
      (Offset(190.6, 147.0), false),
      (Offset(112.5, 168.6), false),
      (Offset(141.2, 134.0), false),
      (Offset(194.3, 275.8), false),
      (Offset(177.7, 144.7), true),
      (Offset(261.1, 215.1), false),
      (Offset(117.3, 204.9), false),
      (Offset(223.6, 101.0), false),
      (Offset(165.3, 188.0), false),
      (Offset(154.1, 101.8), false),
      (Offset(127.5, 157.0), false),
      (Offset(269.0, 138.7), true),
      (Offset(166.1, 230.2), false),
      (Offset(146.7, 266.2), false),
      (Offset(181.9, 216.2), false),
      (Offset(175.6, 239.7), false),
      (Offset(99.7, 156.0), false),
      (Offset(246.3, 135.7), false),
      (Offset(187.2, 209.0), true),
      (Offset(126.8, 186.5), false),
      (Offset(207.9, 237.8), false),
      (Offset(278.5, 221.8), false),
      (Offset(164.3, 228.3), false),
      (Offset(254.4, 156.8), false),
      (Offset(220.0, 241.2), false),
      (Offset(179.6, 238.6), true),
      (Offset(149.1, 211.2), false),
      (Offset(147.6, 181.4), false),
      (Offset(197.2, 257.7), false),
      (Offset(99.5, 214.6), false),
      (Offset(130.6, 122.5), false),
      (Offset(120.5, 182.9), false),
      (Offset(168.1, 135.8), true),
      (Offset(113.0, 248.4), false),
      (Offset(189.5, 266.3), false),
      (Offset(151.2, 243.0), false),
      (Offset(156.6, 217.2), false),
      (Offset(250.3, 131.6), false),
      (Offset(200.0, 168.4), false),
      (Offset(172.6, 201.5), true),
      (Offset(214.3, 202.9), false),
      (Offset(209.0, 289.9), false),
      (Offset(232.9, 244.8), false),
    ];
    for (final s in rawStars) {
      stars.add((
        pos: s.$1,
        radius: s.$2 ? 1.9 : 0.9,
        alpha: s.$2 ? 0.95 : 0.55,
      ));
    }

    const lines = [
      [Offset(202.3, 183.3), Offset(199.7, 228.2), Offset(113.5, 174.0)],
      [Offset(177.7, 144.7), Offset(261.1, 215.1), Offset(117.3, 204.9)],
      [Offset(269.0, 138.7), Offset(166.1, 230.2), Offset(146.7, 266.2)],
      [Offset(187.2, 209.0), Offset(126.8, 186.5), Offset(207.9, 237.8)],
      [Offset(179.6, 238.6), Offset(149.1, 211.2), Offset(147.6, 181.4)],
      [Offset(168.1, 135.8), Offset(113.0, 248.4), Offset(189.5, 266.3)],
      [Offset(172.6, 201.5), Offset(214.3, 202.9), Offset(209.0, 289.9)],
    ];
    for (var i = 0; i < lines.length; i++) {
      final stagger = i * 0.02;
      constellationPaths.add(
        _TimedPath(
          _buildPolylinePath(lines[i]),
          start: 0.36 + stagger,
          end: 0.50 + stagger,
          width: 0.5,
          color: starlight,
          opacity: 0.30,
          glowAlpha: 0.10,
        ),
      );
    }
  }

  void _buildCore() {
    const eightStarPts = [
      Offset(190.0, 156.0),
      Offset(214.0, 214.0),
      Offset(156.0, 190.0),
      Offset(214.0, 166.0),
      Offset(190.0, 224.0),
      Offset(166.0, 166.0),
      Offset(224.0, 190.0),
      Offset(166.0, 214.0),
    ];
    const octagonPts = [
      Offset(205.7, 196.5),
      Offset(196.5, 205.7),
      Offset(183.5, 205.7),
      Offset(174.3, 196.5),
      Offset(174.3, 183.5),
      Offset(183.5, 174.3),
      Offset(196.5, 174.3),
      Offset(205.7, 183.5),
    ];

    final starPath = _buildPolygonPath(eightStarPts);
    octagonPath = _buildPolygonPath(octagonPts);
    translucentFills.add((path: starPath, color: violet, alpha: 0.12));

    corePaths.addAll([
      _TimedPath(
        starPath,
        start: 0.04,
        end: 0.24,
        width: 1.1,
        color: gold,
        opacity: 1.0,
      ),
      _TimedPath(
        octagonPath,
        start: 0.02,
        end: 0.18,
        width: 1.2,
        color: violet,
        opacity: 1.0,
      ),
    ]);
  }

  void _buildRunes() {
    const runes = ['ᛏ', 'ᚱ', 'ᚢ', 'ᚦ', 'ᛁ', 'ᛋ', 'ᚨ', 'ᛒ', 'ᛟ', 'ᚢ', 'ᛖ', 'ᛚ'];
    for (var i = 0; i < runes.length; i++) {
      final deg = 20.7 + i * 30.0;
      final rad = (deg - 90.0) * math.pi / 180.0;
      final pos = center + Offset(math.cos(rad), math.sin(rad)) * 133.5;
      final color = i.isEven ? gold : rose;
      final tp = TextPainter(
        text: TextSpan(
          text: runes[i],
          style: TextStyle(
            fontFamily: 'Noto Sans Runic',
            fontFamilyFallback: const [
              'Segoe UI Historic',
              'Segoe UI Symbol',
              'Apple Symbols',
              'Junicode',
              'sans-serif',
            ],
            fontSize: 18,
            fontWeight: FontWeight.w500,
            color: color,
            shadows: [
              Shadow(color: color.withValues(alpha: 0.55), blurRadius: 8),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      ringRunes.add(_GlyphOnRing(tp, pos, deg * math.pi / 180.0));
    }
  }

  static const runeCellLogical = 40.0;
  static const runeSheetScale = 2.0;

  ui.Image? _runeSheetImage;
  ui.Image? _ticksImage;
  ui.Image? _outerDialImage;
  ui.Image? _dashedAndSpokesImage;
  ui.Image? _completedInnerSealImage;

  ui.Image get runeSheetImage => _runeSheetImage ??= _bakeRuneSheet();
  ui.Image get ticksImage => _ticksImage ??= _bakeTicksLayer();
  ui.Image get outerDialImage => _outerDialImage ??= _bakeOuterDialLayer();
  ui.Image get dashedAndSpokesImage =>
      _dashedAndSpokesImage ??= _bakeDashedAndSpokesLayer();
  ui.Image get completedInnerSealImage =>
      _completedInnerSealImage ??= _bakeCompletedInnerSeal();

  ui.Image _bakeSealLayer(void Function(Canvas canvas) draw) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(sealLayerScale);
    draw(canvas);
    final picture = recorder.endRecording();
    final px = (sealLayerDim * sealLayerScale).toInt();
    final image = picture.toImageSync(px, px);
    picture.dispose();
    return image;
  }

  void _drawTicks(Canvas canvas) {
    final majorGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.2 + 4.5
      ..color = gold.withValues(alpha: 0.22);
    final majorPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.2
      ..color = gold.withValues(alpha: 0.90);
    final minorPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.7
      ..color = gold.withValues(alpha: 0.55);

    for (var i = 0; i < 120; i++) {
      final rad = i * 3.0 * math.pi / 180.0;
      final dir = Offset(math.cos(rad), math.sin(rad));
      final isMajor = i % 10 == 0;
      final isMedium = i % 10 == 5;
      final innerR = isMajor ? 164.0 : (isMedium ? 168.0 : 171.0);
      final p1 = Offset(center.dx + dir.dx * 174.0, center.dy + dir.dy * 174.0);
      final p2 = Offset(center.dx + dir.dx * innerR, center.dy + dir.dy * innerR);
      if (isMajor) {
        canvas.drawLine(p1, p2, majorGlow);
        canvas.drawLine(p1, p2, majorPaint);
      } else {
        canvas.drawLine(p1, p2, minorPaint);
      }
    }
  }

  ui.Image _bakeTicksLayer() => _bakeSealLayer(_drawTicks);

  ui.Image _bakeOuterDialLayer() => _bakeSealLayer((canvas) {
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final crispPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    _drawTimedPaths(
      canvas,
      outerDialPaths,
      t: 1.0,
      exitFade: 1.0,
      bloomEased: 0.0,
      bloomLerpTarget: starlight,
      bloomLerpStrength: 0.0,
      glowPad: 4.5,
      glowBloomPad: 0.0,
      defaultGlowAlpha: -1.0,
      glowPaint: glowPaint,
      crispPaint: crispPaint,
    );
    _drawTicks(canvas);
  });

  void _drawDashedAndSpokes(Canvas canvas) {
    final outerDashed = _buildDashedCirclePath(center, 122, 2, 4);
    final innerDashed = _buildDashedCirclePath(center, 88, 5, 3);
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final crispPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    glowPaint
      ..strokeWidth = 0.6 + 4.5
      ..color = violet.withValues(alpha: 0.08);
    canvas.drawPath(outerDashed, glowPaint);
    crispPaint
      ..strokeWidth = 0.6
      ..color = violet.withValues(alpha: 0.35);
    canvas.drawPath(outerDashed, crispPaint);

    glowPaint
      ..strokeWidth = 0.8 + 4.5
      ..color = violet.withValues(alpha: 0.12);
    canvas.drawPath(innerDashed, glowPaint);
    crispPaint
      ..strokeWidth = 0.8
      ..color = violet.withValues(alpha: 0.50);
    canvas.drawPath(innerDashed, crispPaint);

    final goldSpokeGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.6 + 4.5
      ..color = gold.withValues(alpha: 0.10);
    final goldSpoke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.6
      ..color = gold.withValues(alpha: 0.45);
    final violetSpokeGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.6 + 4.5
      ..color = violet.withValues(alpha: 0.10);
    final violetSpoke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.6
      ..color = violet.withValues(alpha: 0.45);

    for (var i = 0; i < 24; i++) {
      final rad = i * 15.0 * math.pi / 180.0;
      final dir = Offset(math.cos(rad), math.sin(rad));
      final isEven = i.isEven;
      final outerR = isEven ? 104.0 : 88.0;
      final p1 = Offset(center.dx + dir.dx * 62.0, center.dy + dir.dy * 62.0);
      final p2 = Offset(center.dx + dir.dx * outerR, center.dy + dir.dy * outerR);
      canvas.drawLine(p1, p2, isEven ? goldSpokeGlow : violetSpokeGlow);
      canvas.drawLine(p1, p2, isEven ? goldSpoke : violetSpoke);
    }
  }

  ui.Image _bakeDashedAndSpokesLayer() => _bakeSealLayer(_drawDashedAndSpokes);

  ui.Image _bakeCompletedInnerSeal() => _bakeSealLayer((canvas) {
    final fillPaint = Paint();
    final strokePaint = Paint()..style = PaintingStyle.stroke;
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final crispPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (final f in translucentFills) {
      fillPaint.color = f.color.withValues(alpha: f.alpha);
      canvas.drawPath(f.path, fillPaint);
    }

    _drawDashedAndSpokes(canvas);

    for (final list in [innerStructurePaths, constellationPaths, corePaths]) {
      _drawTimedPaths(
        canvas,
        list,
        t: 1.0,
        exitFade: 1.0,
        bloomEased: 0.0,
        bloomLerpTarget: starlight,
        bloomLerpStrength: 0.0,
        glowPad: 4.5,
        glowBloomPad: 0.0,
        defaultGlowAlpha: -1.0,
        glowPaint: glowPaint,
        crispPaint: crispPaint,
      );
    }

    for (final n in squareNodes) {
      fillPaint.color = voidBg;
      canvas.drawCircle(n.pos, 3.4, fillPaint);
      strokePaint
        ..strokeWidth = 1.4
        ..color = n.color;
      canvas.drawCircle(n.pos, 3.4, strokePaint);
      fillPaint.color = starlight;
      canvas.drawCircle(n.pos, 1.2, fillPaint);
    }

    for (final ep in axisEndpoints) {
      fillPaint.color = voidBg;
      canvas.drawCircle(ep, 5.0, fillPaint);
      strokePaint
        ..strokeWidth = 1.4
        ..color = gold;
      canvas.drawCircle(ep, 5.0, strokePaint);
      fillPaint.color = gold;
      canvas.drawCircle(ep, 1.8, fillPaint);
    }
  });

  ui.Image _bakeRuneSheet() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(runeSheetScale);
    for (var i = 0; i < ringRunes.length; i++) {
      final g = ringRunes[i];
      final cellCenterX = i * runeCellLogical + runeCellLogical * 0.5;
      const cellCenterY = runeCellLogical * 0.5;
      g.painter.paint(
        canvas,
        Offset(
          cellCenterX - g.painter.width * 0.5,
          cellCenterY - g.painter.height * 0.5,
        ),
      );
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (ringRunes.length * runeCellLogical * runeSheetScale).toInt(),
      (runeCellLogical * runeSheetScale).toInt(),
    );
    picture.dispose();
    return image;
  }

  void dispose() {
    _runeSheetImage?.dispose();
    _runeSheetImage = null;
    _ticksImage?.dispose();
    _ticksImage = null;
    _outerDialImage?.dispose();
    _outerDialImage = null;
    _dashedAndSpokesImage?.dispose();
    _dashedAndSpokesImage = null;
    _completedInnerSealImage?.dispose();
    _completedInnerSealImage = null;
    for (final g in ringRunes) {
      g.painter.dispose();
    }
  }
}

class _SanctumAwakeningPainter extends CustomPainter {
  _SanctumAwakeningPainter({required this.progress, required this.geometry})
    : _runeSheet = geometry.runeSheetImage,
      _ticksImage = geometry.ticksImage,
      _outerDialImage = geometry.outerDialImage,
      _dashedAndSpokesImage = geometry.dashedAndSpokesImage,
      _completedInnerSealImage = geometry.completedInnerSealImage,
      _runeTransforms = Float32List(geometry.ringRunes.length * 4),
      _runeRects = Float32List(geometry.ringRunes.length * 4),
      _runeColors = Int32List(geometry.ringRunes.length),
      super(repaint: progress);

  final Animation<double> progress;
  final _SanctumSvgGeometry geometry;
  final ui.Image _runeSheet;
  final ui.Image _ticksImage;
  final ui.Image _outerDialImage;
  final ui.Image _dashedAndSpokesImage;
  final ui.Image _completedInnerSealImage;

  final Float32List _runeTransforms;
  final Float32List _runeRects;
  final Int32List _runeColors;

  final Paint _fillPaint = Paint();
  final Paint _shaderPaint = Paint();
  final Paint _strokePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _layerPaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _glowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Paint _crispPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  static final Paint _atlasPaint = Paint()
    ..filterQuality = FilterQuality.medium;

  static const _bgStops = [0.0, 0.55, 1.0];
  static const _haloStops = [0.0, 0.45, 0.85, 1.0];
  static const _flashStops = [0.0, 0.30, 0.60, 0.84, 1.0];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = progress.value;

    const violet = _SanctumSvgGeometry.violet;
    const violetDeep = _SanctumSvgGeometry.violetDeep;
    const gold = _SanctumSvgGeometry.gold;
    const starlight = _SanctumSvgGeometry.starlight;
    const voidBg = _SanctumSvgGeometry.voidBg;

    // After peak bloom (0.85), hold opaque starlight briefly while AuthScreen
    // clears beneath, then dissolve cleanly as a single veil with no ghosting.
    if (t >= 0.85) {
      final dissolveT = ((t - 0.89) / 0.11).clamp(0.0, 1.0);
      final veilAlpha = 1.0 - Curves.easeOutCubic.transform(dissolveT);
      if (veilAlpha > 0.005) {
        _fillPaint
          ..shader = null
          ..color = starlight.withValues(alpha: veilAlpha);
        canvas.drawRect(Offset.zero & size, _fillPaint);
      }
      return;
    }

    final enterFade = (t / 0.12).clamp(0.0, 1.0);
    const exitFade = 1.0;

    final bloomT = ((t - 0.64) / 0.21).clamp(0.0, 1.0);
    final bloomEased = Curves.easeInCubic.transform(bloomT);

    final center = Offset(size.width * 0.5, size.height * 0.5);

    final bgAlpha = enterFade;
    _shaderPaint.shader = ui.Gradient.radial(
      center,
      size.longestSide * 0.65,
      [
        const Color(0xFF1C1030).withValues(alpha: 0.96 * bgAlpha),
        const Color(0xFF0E0818).withValues(alpha: 0.97 * bgAlpha),
        voidBg.withValues(alpha: 0.98 * bgAlpha),
      ],
      _bgStops,
    );
    canvas.drawRect(Offset.zero & size, _shaderPaint);
    _shaderPaint.shader = null;

    final baseDiameter = math.min(size.shortestSide * 0.86, 440.0);
    final baseScale = baseDiameter / 380.0;
    final growthScale = 1.0 + bloomEased * 1.15;

    final haloRadius = (baseDiameter * 0.58) * (1.0 + bloomEased * 1.35);
    _shaderPaint.shader = ui.Gradient.radial(
      center,
      haloRadius,
      [
        violet.withValues(
          alpha: (0.34 * enterFade + 0.45 * bloomEased) * exitFade,
        ),
        violetDeep.withValues(alpha: 0.16 * enterFade * exitFade),
        violetDeep.withValues(alpha: 0.04 * enterFade * exitFade),
        Colors.transparent,
      ],
      _haloStops,
    );
    canvas.drawCircle(center, haloRadius, _shaderPaint);
    _shaderPaint.shader = null;

    if (exitFade > 0.01) {
      final lockT = Curves.easeOutCubic.transform((t / 0.65).clamp(0.0, 1.0));
      final outerSpin = (1.0 - lockT) * -0.26 + bloomEased * 0.24;
      final innerSpin = (1.0 - lockT) * 0.20 - bloomEased * 0.18;

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(baseScale * growthScale);

      // 1. Inner rotating structure, translucent fills, constellations & axis
      canvas.save();
      canvas.rotate(innerSpin);
      canvas.translate(-190.0, -190.0);

      if (t >= 0.64) {
        _layerPaint.color = Color.fromRGBO(255, 255, 255, exitFade);
        canvas.drawImageRect(
          _completedInnerSealImage,
          _SanctumSvgGeometry.sealLayerSrc,
          _SanctumSvgGeometry.sealLayerDst,
          _layerPaint,
        );
      } else {
        final fillReveal = ((t - 0.28) / 0.28).clamp(0.0, 1.0) * exitFade;
        if (fillReveal > 0) {
          for (final f in geometry.translucentFills) {
            _fillPaint.color = f.color.withValues(alpha: f.alpha * fillReveal);
            canvas.drawPath(f.path, _fillPaint);
          }
        }

        final dashedAlpha = ((t - 0.20) / 0.26).clamp(0.0, 1.0) * exitFade;
        if (dashedAlpha > 0.01) {
          _layerPaint.color = Color.fromRGBO(255, 255, 255, dashedAlpha);
          canvas.drawImageRect(
            _dashedAndSpokesImage,
            _SanctumSvgGeometry.sealLayerSrc,
            _SanctumSvgGeometry.sealLayerDst,
            _layerPaint,
          );
        }

        _drawSanctumPaths(
          canvas,
          geometry.innerStructurePaths,
          t: t,
          exitFade: exitFade,
          bloomEased: bloomEased,
        );

        _drawSanctumPaths(
          canvas,
          geometry.constellationPaths,
          t: t,
          exitFade: exitFade,
          bloomEased: bloomEased,
        );

        // Square vertex nodes & diagonal axis endpoints
        final nodeReveal = ((t - 0.44) / 0.20).clamp(0.0, 1.0) * exitFade;
        if (nodeReveal > 0) {
          for (var i = 0; i < geometry.squareNodes.length; i++) {
            final itemT = ((nodeReveal * 8.0) - i * 0.45).clamp(0.0, 1.0);
            if (itemT <= 0) continue;
            final n = geometry.squareNodes[i];
            _drawRingedNode(
              canvas,
              pos: n.pos,
              outerR: 3.4,
              innerR: 1.2,
              strokeWidth: 1.4,
              ringColor: n.color,
              coreColor: starlight,
              voidColor: voidBg,
              alpha: itemT * exitFade,
            );
          }
          final axisNodeT = ((t - 0.48) / 0.14).clamp(0.0, 1.0) * exitFade;
          if (axisNodeT > 0) {
            for (final ep in _SanctumSvgGeometry.axisEndpoints) {
              _drawRingedNode(
                canvas,
                pos: ep,
                outerR: 5.0,
                innerR: 1.8,
                strokeWidth: 1.4,
                ringColor: gold,
                coreColor: gold,
                voidColor: voidBg,
                alpha: axisNodeT,
              );
            }
          }
        }

        _drawSanctumPaths(
          canvas,
          geometry.corePaths,
          t: t,
          exitFade: exitFade,
          bloomEased: bloomEased,
        );
      }

      // Twinkling constellation starfield (always animated on top)
      final starReveal = ((t - 0.34) / 0.26).clamp(0.0, 1.0) * exitFade;
      if (starReveal > 0) {
        final sixPiT = t * math.pi * 6.0;
        for (var i = 0; i < geometry.stars.length; i++) {
          final s = geometry.stars[i];
          final pulse = 0.72 + 0.28 * math.sin(sixPiT + i * 0.85);
          _fillPaint.color = starlight.withValues(
            alpha: s.alpha * starReveal * pulse,
          );
          canvas.drawCircle(s.pos, s.radius, _fillPaint);
        }
      }

      // Octagon dark occluder + 3-tier pulsing core
      final octAlpha = ((t - 0.10) / 0.16).clamp(0.0, 1.0) *
          (1.0 - bloomEased * 0.85) *
          exitFade;
      if (octAlpha > 0) {
        _fillPaint.color = voidBg.withValues(alpha: octAlpha);
        canvas.drawPath(geometry.octagonPath, _fillPaint);
        _strokePaint
          ..strokeWidth = 1.2
          ..color = violet.withValues(alpha: exitFade);
        canvas.drawPath(geometry.octagonPath, _strokePaint);
      }

      final coreT = (t / 0.22).clamp(0.0, 1.0) * exitFade;
      if (coreT > 0) {
        final pulse = 1.0 + 0.14 * math.sin(t * math.pi * 8.0);
        _fillPaint.color = violet.withValues(alpha: 0.45 * coreT);
        canvas.drawCircle(_SanctumSvgGeometry.center, 9.0 * coreT * pulse, _fillPaint);
        _fillPaint.color = starlight.withValues(alpha: coreT);
        canvas.drawCircle(_SanctumSvgGeometry.center, 5.0 * coreT, _fillPaint);
        _fillPaint.color = Colors.white.withValues(alpha: coreT);
        canvas.drawCircle(_SanctumSvgGeometry.center, 2.0 * coreT, _fillPaint);
      }

      canvas.restore();

      // 2. Outer rotating astrolabe dial, orbital dots & batched 12 runes
      canvas.save();
      canvas.rotate(outerSpin);
      canvas.translate(-190.0, -190.0);

      if (t >= 0.42) {
        _layerPaint.color = Color.fromRGBO(255, 255, 255, exitFade);
        canvas.drawImageRect(
          _outerDialImage,
          _SanctumSvgGeometry.sealLayerSrc,
          _SanctumSvgGeometry.sealLayerDst,
          _layerPaint,
        );
      } else {
        _drawSanctumPaths(
          canvas,
          geometry.outerDialPaths,
          t: t,
          exitFade: exitFade,
          bloomEased: bloomEased,
        );
        final tickAlpha = ((t - 0.20) / 0.22).clamp(0.0, 1.0) * exitFade;
        if (tickAlpha > 0.01) {
          _layerPaint.color = Color.fromRGBO(255, 255, 255, tickAlpha);
          canvas.drawImageRect(
            _ticksImage,
            _SanctumSvgGeometry.sealLayerSrc,
            _SanctumSvgGeometry.sealLayerDst,
            _layerPaint,
          );
        }
      }

      final dotReveal = ((t - 0.32) / 0.22).clamp(0.0, 1.0) * exitFade;
      if (dotReveal > 0) {
        for (var i = 0; i < geometry.orbitalDots.length; i++) {
          final itemT = ((dotReveal * 12.0) - i * 0.55).clamp(0.0, 1.0);
          if (itemT <= 0) continue;
          final d = geometry.orbitalDots[i];
          _fillPaint.color = d.color.withValues(alpha: itemT * exitFade);
          canvas.drawCircle(d.pos, 2.6 * itemT, _fillPaint);
        }
      }

      final runeReveal = ((t - 0.42) / 0.24).clamp(0.0, 1.0) * exitFade;
      if (runeReveal > 0.02) {
        const sheetScale = _SanctumSvgGeometry.runeSheetScale;
        const cellLogical = _SanctumSvgGeometry.runeCellLogical;
        const cellPx = cellLogical * sheetScale;
        const anchor = cellPx * 0.5;
        var activeCount = 0;

        for (var i = 0; i < geometry.ringRunes.length; i++) {
          final itemT = ((runeReveal * 12.0) - i * 0.55).clamp(0.0, 1.0);
          if (itemT <= 0.02) continue;
          final g = geometry.ringRunes[i];
          final scale = (0.82 + 0.18 * itemT) / sheetScale;
          final scos = scale * math.cos(g.angle);
          final ssin = scale * math.sin(g.angle);
          final tx = g.position.dx - scos * anchor + ssin * anchor;
          final ty = g.position.dy - ssin * anchor - scos * anchor;

          final tIdx = activeCount * 4;
          _runeTransforms[tIdx] = scos;
          _runeTransforms[tIdx + 1] = ssin;
          _runeTransforms[tIdx + 2] = tx;
          _runeTransforms[tIdx + 3] = ty;

          final left = i * cellPx;
          _runeRects[tIdx] = left;
          _runeRects[tIdx + 1] = 0.0;
          _runeRects[tIdx + 2] = left + cellPx;
          _runeRects[tIdx + 3] = cellPx;

          final alphaByte = (itemT * exitFade * 255.0).round().clamp(0, 255);
          _runeColors[activeCount] = (alphaByte << 24) | 0x00FFFFFF;
          activeCount++;
        }

        if (activeCount > 0) {
          canvas.drawRawAtlas(
            _runeSheet,
            Float32List.sublistView(_runeTransforms, 0, activeCount * 4),
            Float32List.sublistView(_runeRects, 0, activeCount * 4),
            Int32List.sublistView(_runeColors, 0, activeCount),
            BlendMode.modulate,
            null,
            _atlasPaint,
          );
        }
      }

      canvas.restore();
      canvas.restore();
    }

    if (bloomEased > 0) {
      final flashRadius = size.longestSide * (0.30 + bloomEased * 1.15);
      final flashAlpha = (bloomEased * exitFade).clamp(0.0, 1.0);
      _shaderPaint.shader = ui.Gradient.radial(
        center,
        flashRadius,
        [
          Colors.white.withValues(alpha: flashAlpha),
          starlight.withValues(alpha: flashAlpha * 0.96),
          violet.withValues(alpha: flashAlpha * 0.85),
          const Color(0xFF4C1D95).withValues(alpha: flashAlpha * 0.55),
          Colors.transparent,
        ],
        _flashStops,
      );
      canvas.drawCircle(center, flashRadius, _shaderPaint);
      _shaderPaint.shader = null;
      if (bloomEased > 0.55) {
        final fullCover = ((bloomEased - 0.55) / 0.45).clamp(0.0, 1.0);
        _fillPaint.color = Color.lerp(
          violet,
          starlight,
          fullCover,
        )!.withValues(alpha: fullCover * exitFade);
        canvas.drawRect(Offset.zero & size, _fillPaint);
      }
    }
  }

  void _drawSanctumPaths(
    Canvas canvas,
    List<_TimedPath> paths, {
    required double t,
    required double exitFade,
    required double bloomEased,
  }) => _drawTimedPaths(
    canvas,
    paths,
    t: t,
    exitFade: exitFade,
    bloomEased: bloomEased,
    bloomLerpTarget: _SanctumSvgGeometry.starlight,
    bloomLerpStrength: 0.60,
    glowPad: 4.5,
    glowBloomPad: 3.0,
    defaultGlowAlpha: -1.0,
    glowPaint: _glowPaint,
    crispPaint: _crispPaint,
  );

  void _drawRingedNode(
    Canvas canvas, {
    required Offset pos,
    required double outerR,
    required double innerR,
    required double strokeWidth,
    required Color ringColor,
    required Color coreColor,
    required Color voidColor,
    required double alpha,
  }) {
    _fillPaint.color = voidColor.withValues(alpha: alpha);
    canvas.drawCircle(pos, outerR, _fillPaint);
    _strokePaint
      ..strokeWidth = strokeWidth
      ..color = ringColor.withValues(alpha: alpha);
    canvas.drawCircle(pos, outerR, _strokePaint);
    _fillPaint.color = coreColor.withValues(alpha: alpha);
    canvas.drawCircle(pos, innerR, _fillPaint);
  }

  @override
  bool shouldRepaint(covariant _SanctumAwakeningPainter oldDelegate) =>
      oldDelegate.geometry != geometry;
}
