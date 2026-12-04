import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';

/// Paints the deep nocturnal fantasy backdrop, vignette, ambient nebula glows,
/// and parallax starfield behind the landing screen.
class ArcaneBackdrop extends StatelessWidget {
  const ArcaneBackdrop({
    super.key,
    required this.animation,
    this.scrollOffset,
  });

  final Animation<double> animation;
  final ValueListenable<double>? scrollOffset;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ArcaneBackdropPainter(
            progress: animation,
            scrollOffset: scrollOffset,
            palette: p,
            cursedViolet: AnomalyClass.cursed.color,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

/// Paints the rotating Runic Astrolabe Seal and luminous core aura, designed
/// to sit centered directly behind the transparent Codex emblem.
class ArcaneSealRing extends StatelessWidget {
  const ArcaneSealRing({
    super.key,
    required this.animation,
    this.size = 350,
  });

  final Animation<double> animation;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final safeSize = math.max(0.0, size);
    return IgnorePointer(
      child: RepaintBoundary(
        child: SizedBox(
          width: safeSize,
          height: safeSize,
          child: CustomPaint(
            painter: _ArcaneSealPainter(
              progress: animation,
              palette: p,
              cursedViolet: AnomalyClass.cursed.color,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcaneBackdropPainter extends CustomPainter {
  _ArcaneBackdropPainter({
    required this.progress,
    required this.scrollOffset,
    required this.palette,
    required this.cursedViolet,
  }) : super(
         repaint: scrollOffset == null
             ? progress
             : Listenable.merge([progress, scrollOffset]),
       );

  final Animation<double> progress;
  final ValueListenable<double>? scrollOffset;
  final CodexPalette palette;
  final Color cursedViolet;

  final Paint _bgPaint = Paint();
  final Paint _glowPaint = Paint();
  final Paint _vignettePaint = Paint();
  final Paint _starPaint = Paint()..style = PaintingStyle.fill;

  Size? _cachedSize;
  CodexThemeMode? _cachedMode;
  ui.Shader? _cachedBaseShader;
  ui.Shader? _cachedVignetteShader;

  static final List<({double fx, double fy, double radius, bool isViolet, double phase})>
  _stars = List.generate(28, (i) {
    return (
      fx: (i * 0.381966) % 1.0,
      fy: (i * 0.754877) % 1.0,
      radius: (i % 4 == 0) ? 1.8 : 1.05,
      isViolet: i % 3 == 0,
      phase: i * 1.3,
    );
  });

  void _ensureStaticShaders(Size size, bool isDark) {
    if (_cachedSize == size && _cachedMode == palette.mode) return;
    _cachedSize = size;
    _cachedMode = palette.mode;

    final baseColors = isDark
        ? const [
            Color(0xFF09060E),
            Color(0xFF150D20),
            Color(0xFF110D12),
            Color(0xFF070509),
          ]
        : [
            palette.background,
            Color.lerp(palette.background, cursedViolet, 0.08)!,
            palette.surface,
            palette.background,
          ];
    _cachedBaseShader = ui.Gradient.linear(
      Offset.zero,
      Offset(size.width * 0.4, size.height),
      baseColors,
      const [0.0, 0.38, 0.72, 1.0],
    );
    _cachedVignetteShader = isDark
        ? ui.Gradient.radial(
            Offset(size.width * 0.5, size.height * 0.45),
            size.longestSide * 0.75,
            [
              Colors.transparent,
              const Color(0xFF040207).withValues(alpha: 0.62),
            ],
            const [0.45, 1.0],
          )
        : null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = progress.value;
    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2);
    final isDark = palette.mode == CodexThemeMode.dark;
    final scroll = scrollOffset?.value ?? 0.0;

    _ensureStaticShaders(size, isDark);
    _bgPaint.shader = _cachedBaseShader;
    canvas.drawRect(Offset.zero & size, _bgPaint);

    final heroGlowCenter = Offset(
      size.width * 0.5,
      size.height * 0.38 - scroll * 0.30,
    );
    final heroGlowRadius = math.min(size.width * 0.78, 380.0);
    _glowPaint.shader = ui.Gradient.radial(
      heroGlowCenter,
      heroGlowRadius,
      [
        cursedViolet.withValues(alpha: (isDark ? 0.22 : 0.11) + 0.05 * pulse),
        palette.accent.withValues(alpha: isDark ? 0.09 : 0.06),
        Colors.transparent,
      ],
      const [0.0, 0.48, 1.0],
    );
    canvas.drawCircle(heroGlowCenter, heroGlowRadius, _glowPaint);

    final lowerGlowCenter = Offset(
      size.width * 0.5,
      size.height * 0.85 - scroll * 0.15,
    );
    final lowerGlowRadius = size.longestSide * 0.55;
    _glowPaint.shader = ui.Gradient.radial(
      lowerGlowCenter,
      lowerGlowRadius,
      [
        const Color(0xFF5D2D91).withValues(alpha: isDark ? 0.24 : 0.09),
        cursedViolet.withValues(alpha: isDark ? 0.10 : 0.04),
        Colors.transparent,
      ],
      const [0.0, 0.55, 1.0],
    );
    canvas.drawCircle(lowerGlowCenter, lowerGlowRadius, _glowPaint);

    _drawStarfield(canvas, size, t, scroll, isDark);

    if (_cachedVignetteShader != null) {
      _vignettePaint.shader = _cachedVignetteShader;
      canvas.drawRect(Offset.zero & size, _vignettePaint);
    }
  }

  void _drawStarfield(
    Canvas canvas,
    Size size,
    double t,
    double scroll,
    bool isDark,
  ) {
    final parallaxShift = (scroll * 0.08) % size.height;
    final baseAlpha = isDark ? 0.42 : 0.25;
    final fourPiT = t * math.pi * 4;
    for (var i = 0; i < _stars.length; i++) {
      final s = _stars[i];
      final y = (size.height * s.fy - parallaxShift) % size.height;
      final twinkle = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(fourPiT + s.phase));
      final color = s.isViolet ? cursedViolet : palette.accent;
      _starPaint.color = color.withValues(alpha: baseAlpha * twinkle);
      canvas.drawCircle(Offset(size.width * s.fx, y), s.radius, _starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ArcaneBackdropPainter oldDelegate) =>
      oldDelegate.palette != palette || oldDelegate.cursedViolet != cursedViolet;
}

/// Caches pre-baked concentric rings, radial ticks, and 24-rune ring textures
/// for [ArcaneSealRing] per `(size, themeMode)` so rotating renders use 3
/// GPU texture blits instead of 24 TextPainter + 24 drawLine calls per frame.
abstract final class ArcaneSealCache {
  static const _scale = 1.5;
  static const _runes = [
    'ᚠ', 'ᚢ', 'ᚦ', 'ᚨ', 'ᚱ', 'ᚲ', 'ᚷ', 'ᚹ',
    'ᚺ', 'ᚾ', 'ᛁ', 'ᛃ', 'ᛇ', 'ᛈ', 'ᛉ', 'ᛊ',
    'ᛏ', 'ᛒ', 'ᛖ', 'ᛗ', 'ᛚ', 'ᛜ', 'ᛞ', 'ᛟ',
  ];

  static final Map<(int, CodexThemeMode), _SealSpriteBundle> _cache = {};

  static _SealSpriteBundle _forSeal(
    int diameter,
    CodexPalette palette,
    Color cursedViolet,
  ) {
    final safeDim = math.max(32, diameter);
    return _cache.putIfAbsent(
      (safeDim, palette.mode),
      () => _bakeBundle(safeDim.toDouble(), palette, cursedViolet),
    );
  }

  static void warmUp(CodexPalette palette, Color cursedViolet) {
    // Only pre-warm the primary seal size; portal/compact rings bake lazily.
    _forSeal(330, palette, cursedViolet);
  }

  static void clear() {
    for (final b in _cache.values) {
      b.dispose();
    }
    _cache.clear();
  }

  static _SealSpriteBundle _bakeBundle(
    double dim,
    CodexPalette palette,
    Color cursedViolet,
  ) {
    final isDark = palette.mode == CodexThemeMode.dark;
    final radius = dim * 0.5;
    final center = Offset(radius, radius);
    final outerR = radius * 0.94;
    final midR = radius * 0.76;
    final innerR = radius * 0.54;
    final pxDim = (dim * _scale).ceil();

    final goldStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = palette.accent.withValues(alpha: isDark ? 0.34 : 0.25);
    final violetStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = cursedViolet.withValues(alpha: isDark ? 0.40 : 0.26);

    // 1. Static concentric rings
    final ringsRec = ui.PictureRecorder();
    final ringsCanvas = Canvas(ringsRec)..scale(_scale);
    ringsCanvas.drawCircle(center, outerR, goldStroke);
    ringsCanvas.drawCircle(center, outerR - 6, violetStroke);
    ringsCanvas.drawCircle(center, midR, goldStroke);
    ringsCanvas.drawCircle(center, innerR, violetStroke);
    final ringsPic = ringsRec.endRecording();
    final ringsImage = ringsPic.toImageSync(pxDim, pxDim);
    ringsPic.dispose();

    // 2. 24 radial ticks
    final ticksRec = ui.PictureRecorder();
    final ticksCanvas = Canvas(ticksRec)..scale(_scale);
    final rIn = midR + 2;
    for (var i = 0; i < 24; i++) {
      final a = i * math.pi * 2 / 24;
      final dx = math.cos(a);
      final dy = math.sin(a);
      final isMajor = i % 3 == 0;
      final rOut = midR + (isMajor ? 11 : 6);
      ticksCanvas.drawLine(
        Offset(center.dx + dx * rIn, center.dy + dy * rIn),
        Offset(center.dx + dx * rOut, center.dy + dy * rOut),
        isMajor ? goldStroke : violetStroke,
      );
    }
    final ticksPic = ticksRec.endRecording();
    final ticksImage = ticksPic.toImageSync(pxDim, pxDim);
    ticksPic.dispose();

    // 3. 24-rune outer ring
    final runesRec = ui.PictureRecorder();
    final runesCanvas = Canvas(runesRec)..scale(_scale);
    final runeRadius = (outerR + midR) * 0.5 - 1;
    final goldRuneColor = palette.accent.withValues(alpha: isDark ? 0.42 : 0.28);
    final violetRuneColor = cursedViolet.withValues(alpha: isDark ? 0.42 : 0.26);
    for (var i = 0; i < _runes.length; i++) {
      final a = i * math.pi * 2 / 24;
      final tp = TextPainter(
        text: TextSpan(
          text: _runes[i],
          style: TextStyle(
            fontSize: 11,
            color: i.isEven ? goldRuneColor : violetRuneColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      runesCanvas.save();
      runesCanvas.translate(
        center.dx + math.cos(a) * runeRadius,
        center.dy + math.sin(a) * runeRadius,
      );
      runesCanvas.rotate(a + math.pi / 2);
      tp.paint(runesCanvas, Offset(-tp.width * 0.5, -tp.height * 0.5));
      runesCanvas.restore();
      tp.dispose();
    }
    final runesPic = runesRec.endRecording();
    final runeRingImage = runesPic.toImageSync(pxDim, pxDim);
    runesPic.dispose();

    return _SealSpriteBundle(
      dim: dim,
      srcRect: Rect.fromLTWH(0, 0, pxDim.toDouble(), pxDim.toDouble()),
      ringsImage: ringsImage,
      ticksImage: ticksImage,
      runeRingImage: runeRingImage,
    );
  }
}

class _SealSpriteBundle {
  const _SealSpriteBundle({
    required this.dim,
    required this.srcRect,
    required this.ringsImage,
    required this.ticksImage,
    required this.runeRingImage,
  });

  final double dim;
  final Rect srcRect;
  final ui.Image ringsImage;
  final ui.Image ticksImage;
  final ui.Image runeRingImage;

  void dispose() {
    ringsImage.dispose();
    ticksImage.dispose();
    runeRingImage.dispose();
  }
}

class _ArcaneSealPainter extends CustomPainter {
  _ArcaneSealPainter({
    required this.progress,
    required this.palette,
    required this.cursedViolet,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final CodexPalette palette;
  final Color cursedViolet;

  final Paint _auraPaint = Paint();
  final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  final Paint _goldPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;
  final Paint _violetPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3;
  final Path _squarePath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = progress.value;
    final pulse = 0.5 + 0.5 * math.sin(t * math.pi * 2);
    final isDark = palette.mode == CodexThemeMode.dark;
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = size.shortestSide * 0.5;

    // Luminous ethereal purple & gold aura directly behind the transparent logo
    _auraPaint.shader = ui.Gradient.radial(
      center,
      radius,
      [
        cursedViolet.withValues(alpha: (isDark ? 0.34 : 0.18) + 0.08 * pulse),
        palette.accent.withValues(alpha: (isDark ? 0.16 : 0.10) + 0.04 * pulse),
        cursedViolet.withValues(alpha: isDark ? 0.08 : 0.04),
        Colors.transparent,
      ],
      const [0.0, 0.42, 0.72, 1.0],
    );
    canvas.drawCircle(center, radius, _auraPaint);

    final bundle = ArcaneSealCache._forSeal(
      size.shortestSide.round(),
      palette,
      cursedViolet,
    );
    final dstRect = Rect.fromCenter(
      center: center,
      width: size.shortestSide,
      height: size.shortestSide,
    );
    final pulseAlpha = (0.84 + 0.16 * pulse).clamp(0.0, 1.0);
    _spritePaint.color = Color.fromRGBO(255, 255, 255, pulseAlpha);
    canvas.drawImageRect(bundle.ringsImage, bundle.srcRect, dstRect, _spritePaint);

    final midR = radius * 0.76;
    _goldPaint.color = palette.accent.withValues(
      alpha: (isDark ? 0.28 : 0.20) + 0.08 * pulse,
    );
    _violetPaint.color = cursedViolet.withValues(
      alpha: (isDark ? 0.34 : 0.20) + 0.10 * pulse,
    );

    final angleA = t * math.pi * 0.22;
    _drawSquare(canvas, center, midR - 4, angleA, _goldPaint);
    _drawSquare(canvas, center, midR - 4, angleA + math.pi / 4, _violetPaint);

    // Rotated 24-tick ring (1 texture blit)
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angleA * 0.7);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawImageRect(bundle.ticksImage, bundle.srcRect, dstRect, _spritePaint);
    canvas.restore();

    // Counter-rotated 24-rune ring (1 texture blit)
    _spritePaint.color = Colors.white;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-angleA * 0.5);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawImageRect(
      bundle.runeRingImage,
      bundle.srcRect,
      dstRect,
      _spritePaint,
    );
    canvas.restore();
  }

  void _drawSquare(
    Canvas canvas,
    Offset center,
    double radius,
    double rotation,
    Paint paint,
  ) {
    final c = math.cos(rotation) * radius;
    final s = math.sin(rotation) * radius;
    _squarePath
      ..reset()
      ..moveTo(center.dx + c, center.dy + s)
      ..lineTo(center.dx - s, center.dy + c)
      ..lineTo(center.dx - c, center.dy - s)
      ..lineTo(center.dx + s, center.dy - c)
      ..close();
    canvas.drawPath(_squarePath, paint);
  }

  @override
  bool shouldRepaint(covariant _ArcaneSealPainter oldDelegate) =>
      oldDelegate.palette != palette || oldDelegate.cursedViolet != cursedViolet;
}
