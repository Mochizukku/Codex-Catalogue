import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../core/theme/codex_tokens.dart';
import '../models/codex_backdrop_style.dart';

class CustomBaseBackdropPainter extends CustomPainter {
  CustomBaseBackdropPainter({
    required this.style,
    required this.palette,
  });

  final CodexBackdropStyle style;
  final CodexPalette palette;

  static Size? _cachedSize;
  static CodexBackdropStyle? _cachedStyle;
  static CodexPalette? _cachedPalette;
  static ui.Shader? _cachedFillShader;
  static ui.Shader? _cachedVignetteShader;

  /// Releases cached backdrop gradient shaders (used on hot reload or memory pressure).
  static void clearShaderCache() {
    _cachedSize = null;
    _cachedStyle = null;
    _cachedPalette = null;
    _cachedFillShader?.dispose();
    _cachedFillShader = null;
    _cachedVignetteShader?.dispose();
    _cachedVignetteShader = null;
  }

  final Paint _fillPaint = Paint();
  final Paint _mistPaint = Paint();
  final Paint _vignettePaint = Paint();

  void _ensureShaders(
    Size size,
    Color primary,
    Color secondary,
  ) {
    if (_cachedSize == size &&
        _cachedStyle == style &&
        _cachedPalette == palette) {
      return;
    }
    clearShaderCache();
    _cachedSize = size;
    _cachedStyle = style;
    _cachedPalette = palette;

    _cachedFillShader = switch (style.fillMode) {
      CodexBackdropFillMode.solid => null,
      CodexBackdropFillMode.linearGradient => () {
        final rad = style.gradientAngleDeg * math.pi / 180.0;
        final dx = math.cos(rad);
        final dy = math.sin(rad);
        final center = size.center(Offset.zero);
        final halfDiag = size.longestSide * 0.65;
        return ui.Gradient.linear(
          center - Offset(dx * halfDiag, dy * halfDiag),
          center + Offset(dx * halfDiag, dy * halfDiag),
          [primary, secondary, Color.lerp(secondary, primary, 0.45)!],
          const [0.0, 0.55, 1.0],
        );
      }(),
      CodexBackdropFillMode.radialAura => ui.Gradient.radial(
        Offset(size.width * 0.5, size.height * 0.42),
        size.longestSide * 0.72,
        [secondary, Color.lerp(secondary, primary, 0.55)!, primary],
        const [0.0, 0.52, 1.0],
      ),
      CodexBackdropFillMode.vignette => ui.Gradient.radial(
        size.center(Offset.zero),
        size.longestSide * 0.75,
        [secondary, Color.lerp(secondary, primary, 0.6)!, primary],
        const [0.0, 0.5, 1.0],
      ),
    };

    if (style.vignetteIntensity > 0.01) {
      final edgeAlpha = (0.72 * style.vignetteIntensity).clamp(0.0, 0.88);
      _cachedVignetteShader = ui.Gradient.radial(
        size.center(Offset.zero),
        size.longestSide * 0.72,
        [
          Colors.transparent,
          Colors.black.withValues(alpha: edgeAlpha * 0.35),
          Colors.black.withValues(alpha: edgeAlpha),
        ],
        const [0.35, 0.72, 1.0],
      );
    } else {
      _cachedVignetteShader = null;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final primary = style.primaryColor ?? palette.background;
    final secondary =
        style.secondaryColor ?? Color.lerp(primary, palette.accent, 0.16)!;
    final accent = style.accentColor ?? AnomalyClass.cursed.color;
    final rect = Offset.zero & size;

    _ensureShaders(size, primary, secondary);

    if (style.fillMode == CodexBackdropFillMode.solid) {
      _fillPaint
        ..shader = null
        ..color = primary;
      canvas.drawRect(rect, _fillPaint);
    } else {
      _fillPaint.shader = _cachedFillShader;
      canvas.drawRect(rect, _fillPaint);
    }

    if (style.mistIntensity > 0.01) {
      final mistA = 0.24 * style.mistIntensity;
      _drawMistGlow(
        canvas,
        Offset(size.width * 0.14, size.height * 0.14),
        size.shortestSide * 0.52,
        accent.withValues(alpha: mistA),
      );
      _drawMistGlow(
        canvas,
        Offset(size.width * 0.86, size.height * 0.84),
        size.shortestSide * 0.58,
        accent.withValues(alpha: mistA * 0.9),
      );
      _drawMistGlow(
        canvas,
        Offset(size.width * 0.84, size.height * 0.16),
        size.shortestSide * 0.36,
        secondary.withValues(alpha: mistA * 0.75),
      );
    }

    if (_cachedVignetteShader != null) {
      _vignettePaint.shader = _cachedVignetteShader;
      canvas.drawRect(rect, _vignettePaint);
    }
  }

  void _drawMistGlow(Canvas canvas, Offset center, double radius, Color color) {
    if (radius <= 0) return;
    _mistPaint.shader = ui.Gradient.radial(
      center,
      radius,
      [color, color.withValues(alpha: color.a * 0.3), Colors.transparent],
      const [0.0, 0.52, 1.0],
    );
    canvas.drawCircle(center, radius, _mistPaint);
  }

  @override
  bool shouldRepaint(covariant CustomBaseBackdropPainter oldDelegate) =>
      oldDelegate.style != style || oldDelegate.palette != palette;
}

class BackdropEffectPainter extends CustomPainter {
  BackdropEffectPainter({
    required this.style,
    required this.palette,
    required this.progress,
  }) : super(repaint: progress);

  final CodexBackdropStyle style;
  final CodexPalette palette;
  final Animation<double> progress;

  static final List<_ParticleSeed> _seeds = List.generate(84, (i) {
    final rng = math.Random(104729 + i * 7919);
    return _ParticleSeed(
      x: rng.nextDouble(),
      y: rng.nextDouble(),
      size: 0.4 + rng.nextDouble() * 0.6,
      phase: rng.nextDouble() * math.pi * 2,
      speedMult: 0.65 + rng.nextDouble() * 0.7,
      swayAmp: 0.01 + rng.nextDouble() * 0.025,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || style.effect == CodexBackdropEffect.none) return;
    final t = progress.value;
    final accent = style.accentColor ?? palette.accent;
    final secondary = style.secondaryColor ?? AnomalyClass.cursed.color;
    final density = style.effectDensity.clamp(0.1, 1.0);

    switch (style.effect) {
      case CodexBackdropEffect.none:
        return;
      case CodexBackdropEffect.auroraMist:
        _paintAuroraMist(canvas, size, t, accent, secondary, density);
      case CodexBackdropEffect.embers:
        _paintEmbers(canvas, size, t, accent, density);
      case CodexBackdropEffect.dustMotes:
        _paintDustMotes(canvas, size, t, accent, density);
      case CodexBackdropEffect.starfield:
        _paintStarfield(canvas, size, t, accent, density);
      case CodexBackdropEffect.rain:
        _paintRain(canvas, size, t, accent, density);
      case CodexBackdropEffect.vignettePulse:
        _paintVignettePulse(canvas, size, t, accent, density);
      case CodexBackdropEffect.runicRings:
        _paintRunicRings(canvas, size, t, accent, density);
      case CodexBackdropEffect.voidRipples:
        _paintVoidRipples(canvas, size, t, accent, density);
    }
  }

  void _paintAuroraMist(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    Color secondary,
    double density,
  ) {
    final alphaBase = 0.08 + 0.14 * density;
    for (var i = 0; i < 3; i++) {
      final angle = t * math.pi * 2 + i * 2.1;
      final cx = size.width * (0.25 + 0.25 * i + 0.12 * math.sin(angle));
      final cy = size.height * (0.28 + 0.22 * (i % 2) + 0.10 * math.cos(angle));
      final radius = size.shortestSide * (0.38 + 0.12 * density);
      final col = (i.isEven ? accent : secondary).withValues(alpha: alphaBase);
      canvas.drawCircle(
        Offset(cx, cy),
        radius,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(cx, cy),
            radius,
            [col, col.withValues(alpha: col.a * 0.35), Colors.transparent],
            const [0.0, 0.5, 1.0],
          ),
      );
    }
  }

  void _paintEmbers(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    double density,
  ) {
    final count = (12 + 30 * density).round().clamp(12, _seeds.length);
    final paint = Paint();
    final hotCore = Color.lerp(accent, const Color(0xFFFFE5B4), 0.55)!;
    for (var i = 0; i < count; i++) {
      final s = _seeds[i];
      final life = (s.y - t * s.speedMult) % 1.0;
      final wrappedY = life < 0 ? life + 1.0 : life;
      final edgeFade = math.sin(wrappedY * math.pi).clamp(0.0, 1.0);
      final x =
          size.width *
          ((s.x + math.sin(t * math.pi * 2 + s.phase) * s.swayAmp) % 1.0);
      final y = size.height * wrappedY;
      final r = 1.4 + s.size * 2.2;
      paint.color = accent.withValues(alpha: 0.28 * edgeFade);
      canvas.drawCircle(Offset(x, y), r * 2.6, paint);
      paint.color = hotCore.withValues(alpha: 0.72 * edgeFade);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  void _paintDustMotes(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    double density,
  ) {
    final count = (14 + 34 * density).round().clamp(14, _seeds.length);
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final s = _seeds[i];
      final orbit = t * math.pi * 2 + s.phase;
      final x = size.width * (s.x + math.cos(orbit) * s.swayAmp);
      final y = size.height * (s.y + math.sin(orbit * 0.5 + s.phase) * s.swayAmp);
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(orbit * 2));
      final r = 1.2 + s.size * 2.0;
      paint.color = accent.withValues(alpha: 0.18 * twinkle);
      canvas.drawCircle(Offset(x, y), r * 2.4, paint);
      paint.color = accent.withValues(alpha: 0.55 * twinkle);
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  void _paintStarfield(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    double density,
  ) {
    final count = (24 + 60 * density).round().clamp(24, _seeds.length);
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final s = _seeds[i];
      final twinkle =
          0.25 + 0.75 * (0.5 + 0.5 * math.sin(t * math.pi * 4 + s.phase));
      final pos = Offset(s.x * size.width, s.y * size.height);
      final r = 0.8 + s.size * 1.4;
      final starColor = Color.lerp(Colors.white, accent, 0.35)!;
      paint.color = starColor.withValues(alpha: 0.75 * twinkle);
      canvas.drawCircle(pos, r, paint);
      if (i % 7 == 0) {
        final arm = r * 3.4 * twinkle;
        paint.strokeWidth = 0.9;
        paint.color = accent.withValues(alpha: 0.35 * twinkle);
        canvas.drawLine(
          Offset(pos.dx - arm, pos.dy),
          Offset(pos.dx + arm, pos.dy),
          paint,
        );
        canvas.drawLine(
          Offset(pos.dx, pos.dy - arm),
          Offset(pos.dx, pos.dy + arm),
          paint,
        );
      }
    }
  }

  void _paintRain(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    double density,
  ) {
    final count = (20 + 50 * density).round().clamp(20, _seeds.length);
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.1;
    for (var i = 0; i < count; i++) {
      final s = _seeds[i];
      final yNorm = (s.y + t * 2.0 * s.speedMult) % 1.0;
      final xNorm = (s.x + t * 0.25 * s.speedMult) % 1.0;
      final p1 = Offset(xNorm * size.width, yNorm * size.height);
      final len = 14.0 + s.size * 18.0;
      final p2 = Offset(p1.dx - len * 0.18, p1.dy - len);
      paint.color = accent.withValues(alpha: 0.14 + 0.18 * s.size);
      canvas.drawLine(p1, p2, paint);
    }
  }

  void _paintVignettePulse(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    double density,
  ) {
    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2);
    final center = size.center(Offset.zero);
    final radius = size.longestSide * (0.62 + 0.08 * pulse);
    final alpha = (0.08 + 0.18 * density) * (0.45 + 0.55 * pulse);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.radial(
          center,
          radius,
          [
            Colors.transparent,
            accent.withValues(alpha: alpha * 0.45),
            accent.withValues(alpha: alpha),
          ],
          const [0.42, 0.78, 1.0],
        ),
    );
  }

  void _paintRunicRings(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    double density,
  ) {
    final center = size.center(Offset.zero);
    final baseR = size.shortestSide * 0.38;
    final alpha = 0.10 + 0.16 * density;
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = accent.withValues(alpha: alpha);

    for (var ring = 0; ring < 3; ring++) {
      final r = baseR * (0.72 + ring * 0.28);
      final dir = ring.isEven ? 1.0 : -1.0;
      final angleOffset = t * math.pi * 2 * dir;
      final segments = 12 + ring * 6;
      const sweep = math.pi / 22;
      for (var s = 0; s < segments; s++) {
        final start = angleOffset + (s * math.pi * 2 / segments);
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: r),
          start,
          sweep,
          false,
          ringPaint,
        );
      }
      final nodeAngle = angleOffset;
      final nodePos = Offset(
        center.dx + math.cos(nodeAngle) * r,
        center.dy + math.sin(nodeAngle) * r,
      );
      canvas.drawCircle(
        nodePos,
        3.2,
        Paint()..color = accent.withValues(alpha: alpha * 1.6),
      );
    }
  }

  void _paintVoidRipples(
    Canvas canvas,
    Size size,
    double t,
    Color accent,
    double density,
  ) {
    final center = size.center(Offset.zero);
    final maxR = size.longestSide * 0.65;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final waveCount = density > 0.6 ? 4 : 3;
    for (var i = 0; i < waveCount; i++) {
      final phase = (t + i / waveCount) % 1.0;
      final r = maxR * (0.12 + 0.88 * phase);
      final fade = (1.0 - phase) * (0.14 + 0.18 * density);
      paint.color = accent.withValues(alpha: fade.clamp(0.0, 0.45));
      canvas.drawCircle(center, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant BackdropEffectPainter oldDelegate) =>
      oldDelegate.style != style || oldDelegate.palette != palette;
}

class _ParticleSeed {
  const _ParticleSeed({
    required this.x,
    required this.y,
    required this.size,
    required this.phase,
    required this.speedMult,
    required this.swayAmp,
  });

  final double x;
  final double y;
  final double size;
  final double phase;
  final double speedMult;
  final double swayAmp;
}
