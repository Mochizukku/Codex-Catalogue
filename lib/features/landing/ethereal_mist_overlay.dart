import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';

/// Drives the periodic arcane mist & runic animation cycle without blocking
/// widget-test settling, and provides coordinated painters for background and
/// subtle foreground edge wisps.
class LandingAtmosphereController {
  LandingAtmosphereController(TickerProvider vsync)
    : controller = AnimationController(
        vsync: vsync,
        duration: const Duration(milliseconds: 9000),
      );

  final AnimationController controller;
  final ValueNotifier<int> seed = ValueNotifier<int>(0);
  Timer? _initialDelayTimer;
  Timer? _periodicTimer;
  bool disableAnimations = false;

  int get cycleSeed => seed.value;

  void start(bool Function() isActive) {
    _initialDelayTimer = Timer(
      const Duration(milliseconds: 1600),
      () => _trigger(isActive),
    );
    _periodicTimer = Timer.periodic(
      const Duration(milliseconds: 9800),
      (_) => _trigger(isActive),
    );
  }

  void _trigger(bool Function() isActive) {
    if (!isActive() || disableAnimations) return;
    if (controller.isAnimating) return;
    seed.value++;
    controller.forward(from: 0);
  }

  void dispose() {
    _initialDelayTimer?.cancel();
    _periodicTimer?.cancel();
    seed.dispose();
    controller.dispose();
  }
}

/// Renders rich, layered ethereal purple mist, drifting wisps, and rising
/// arcane sparks/runes. Static fog banks are isolated into their own cached
/// [RepaintBoundary] so idle frames do zero painting work.
class EtherealMistOverlay extends StatelessWidget {
  const EtherealMistOverlay({
    super.key,
    required this.animation,
    this.seedListenable,
    this.seed = 0,
    this.foreground = false,
  });

  final Animation<double> animation;
  final ValueListenable<int>? seedListenable;
  final int seed;
  final bool foreground;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final isDark = p.mode == CodexThemeMode.dark;
    final cursedViolet = AnomalyClass.cursed.color;
    const deepAmethyst = Color(0xFF5D2D91);
    const spectralLavender = Color(0xFFD6BAFF);

    final dynamicMist = RepaintBoundary(
      child: CustomPaint(
        painter: _EtherealMistPainter(
          progress: animation,
          seedListenable: seedListenable,
          fallbackSeed: seed,
          cursedViolet: cursedViolet,
          deepAmethyst: deepAmethyst,
          spectralLavender: spectralLavender,
          moteGold: p.accent,
          isDark: isDark,
          foreground: foreground,
        ),
        size: Size.infinite,
      ),
    );

    if (foreground) {
      return IgnorePointer(child: dynamicMist);
    }

    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          RepaintBoundary(
            child: CustomPaint(
              painter: _PersistentFogPainter(
                cursedViolet: cursedViolet,
                deepAmethyst: deepAmethyst,
                isDark: isDark,
              ),
              size: Size.infinite,
            ),
          ),
          dynamicMist,
        ],
      ),
    );
  }
}

class _PersistentFogPainter extends CustomPainter {
  _PersistentFogPainter({
    required this.cursedViolet,
    required this.deepAmethyst,
    required this.isDark,
  });

  final Color cursedViolet;
  final Color deepAmethyst;
  final bool isDark;
  final Paint _paint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final baseAlpha = isDark ? 0.28 : 0.14;
    _drawEllipticalMist(
      canvas,
      _paint,
      Offset(size.width * 0.18, size.height * 0.92),
      size.width * 0.58,
      size.height * 0.26,
      deepAmethyst,
      baseAlpha,
    );
    _drawEllipticalMist(
      canvas,
      _paint,
      Offset(size.width * 0.82, size.height * 0.88),
      size.width * 0.55,
      size.height * 0.28,
      cursedViolet,
      baseAlpha * 0.85,
    );
    _drawEllipticalMist(
      canvas,
      _paint,
      Offset(size.width * 0.12, size.height * 0.14),
      size.width * 0.45,
      size.height * 0.22,
      deepAmethyst,
      baseAlpha * 0.65,
    );
    _drawEllipticalMist(
      canvas,
      _paint,
      Offset(size.width * 0.88, size.height * 0.36),
      size.width * 0.42,
      size.height * 0.24,
      cursedViolet,
      baseAlpha * 0.55,
    );
  }

  @override
  bool shouldRepaint(covariant _PersistentFogPainter oldDelegate) =>
      oldDelegate.isDark != isDark ||
      oldDelegate.cursedViolet != cursedViolet ||
      oldDelegate.deepAmethyst != deepAmethyst;
}

class _EtherealMistPainter extends CustomPainter {
  _EtherealMistPainter({
    required this.progress,
    required this.seedListenable,
    required this.fallbackSeed,
    required this.cursedViolet,
    required this.deepAmethyst,
    required this.spectralLavender,
    required this.moteGold,
    required this.isDark,
    required this.foreground,
  }) : super(
         repaint: seedListenable == null
             ? progress
             : Listenable.merge([progress, seedListenable]),
       );

  final Animation<double> progress;
  final ValueListenable<int>? seedListenable;
  final int fallbackSeed;
  final Color cursedViolet;
  final Color deepAmethyst;
  final Color spectralLavender;
  final Color moteGold;
  final bool isDark;
  final bool foreground;

  final Paint _mistPaint = Paint();
  final Paint _motePaint = Paint()..style = PaintingStyle.fill;
  final Paint _glowPaint = Paint()..style = PaintingStyle.fill;

  static final List<({double phaseBase, double yOffset, double radius, int colorBucket})>
  _sparks = List.generate(20, (i) {
    return (
      phaseBase: (i * 0.618033) % 1.0,
      yOffset: i * 0.085,
      radius: 1.2 + (i % 3) * 0.85,
      colorBucket: i % 3 == 0 ? 0 : (i.isEven ? 1 : 2),
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = progress.value;
    if (t <= 0 || t >= 1) return;

    final waveEnvelope = math.sin(t * math.pi);
    if (waveEnvelope <= 0.002) return;

    final currentSeed = seedListenable?.value ?? fallbackSeed;
    final dir = currentSeed.isEven ? 1.0 : -1.0;

    if (!foreground) {
      _paintRollingMistSurges(canvas, size, t, waveEnvelope, dir);
      _paintArcaneSparks(canvas, size, t, waveEnvelope, currentSeed, dir);
    } else {
      _paintForegroundWisps(canvas, size, t, waveEnvelope, dir);
    }
  }

  void _paintRollingMistSurges(
    Canvas canvas,
    Size size,
    double t,
    double envelope,
    double dir,
  ) {
    final peak = (isDark ? 0.36 : 0.20) * envelope;
    _drawEllipticalMist(
      canvas,
      _mistPaint,
      Offset(
        size.width * (0.5 + 0.38 * (t - 0.5) * dir),
        size.height * (0.76 - 0.08 * math.sin(t * math.pi * 2)),
      ),
      size.width * 0.62,
      size.height * 0.22,
      cursedViolet,
      peak,
    );
    _drawEllipticalMist(
      canvas,
      _mistPaint,
      Offset(
        size.width * (0.5 - 0.42 * (t - 0.5) * dir),
        size.height * (0.52 + 0.06 * math.cos(t * math.pi * 2)),
      ),
      size.width * 0.55,
      size.height * 0.19,
      deepAmethyst,
      peak * 0.92,
    );
    _drawEllipticalMist(
      canvas,
      _mistPaint,
      Offset(
        size.width * (0.28 + 0.46 * t * dir),
        size.height * (0.28 + 0.05 * math.sin(t * math.pi * 3)),
      ),
      size.width * 0.46,
      size.height * 0.16,
      spectralLavender,
      peak * 0.42,
    );
    _drawEllipticalMist(
      canvas,
      _mistPaint,
      Offset(
        size.width * (0.74 - 0.40 * t * dir),
        size.height * (0.90 - 0.12 * t),
      ),
      size.width * 0.64,
      size.height * 0.22,
      cursedViolet,
      peak * 0.95,
    );
  }

  void _paintForegroundWisps(
    Canvas canvas,
    Size size,
    double t,
    double envelope,
    double dir,
  ) {
    // Soft edge-only tendrils so center text stays crystal clear.
    final edgeAlpha = (isDark ? 0.18 : 0.10) * envelope;
    _drawEllipticalMist(
      canvas,
      _mistPaint,
      Offset(size.width * (0.14 + 0.18 * t * dir), size.height * 0.95),
      size.width * 0.48,
      size.height * 0.13,
      spectralLavender,
      edgeAlpha,
    );
    _drawEllipticalMist(
      canvas,
      _mistPaint,
      Offset(size.width * (0.86 - 0.18 * t * dir), size.height * 0.94),
      size.width * 0.46,
      size.height * 0.14,
      cursedViolet,
      edgeAlpha * 1.15,
    );
  }

  void _paintArcaneSparks(
    Canvas canvas,
    Size size,
    double t,
    double envelope,
    int currentSeed,
    double dir,
  ) {
    final seedPhase = currentSeed * 0.29;
    final baseAlpha = (isDark ? 0.65 : 0.42) * envelope;
    final twoPiT = t * math.pi * 2;
    final rise = t * 0.36;

    for (var i = 0; i < _sparks.length; i++) {
      final sp = _sparks[i];
      final phase = (seedPhase + sp.phaseBase) % 1.0;
      final mx = size.width * ((phase + 0.12 * math.sin(twoPiT + i) * dir) % 1.0);
      final my = size.height * (0.96 - ((sp.yOffset + rise) % 0.92));
      final color = switch (sp.colorBucket) {
        0 => moteGold,
        1 => spectralLavender,
        _ => cursedViolet,
      };
      final localFade = math.sin(((t + i * 0.11) % 1.0) * math.pi).clamp(0.0, 1.0);
      final alpha = baseAlpha * localFade;
      if (alpha <= 0.005) continue;

      final center = Offset(mx, my);
      _glowPaint.color = color.withValues(alpha: alpha * 0.35);
      canvas.drawCircle(center, sp.radius * 3.2, _glowPaint);
      _motePaint.color = color.withValues(alpha: alpha);
      canvas.drawCircle(center, sp.radius, _motePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EtherealMistPainter oldDelegate) =>
      oldDelegate.fallbackSeed != fallbackSeed ||
      oldDelegate.seedListenable != seedListenable ||
      oldDelegate.isDark != isDark ||
      oldDelegate.foreground != foreground ||
      oldDelegate.moteGold != moteGold;
}

/// Caches pre-baked 128x128 radial mist sprites so rolling fog and edge wisps
/// render via GPU texture blits without per-frame shader allocations.
abstract final class MistSpriteCache {
  static const _dim = 128;
  static const _stops = [0.0, 0.5, 1.0];
  static final Map<int, ui.Image> _sprites = {};

  static ui.Image spriteFor(Color color) {
    final key = color.toARGB32();
    return _sprites.putIfAbsent(key, () => _bakeSprite(color));
  }

  static void warmUp() {
    spriteFor(AnomalyClass.cursed.color);
    spriteFor(const Color(0xFF5D2D91));
    spriteFor(const Color(0xFFD6BAFF));
  }

  static void clear() {
    for (final img in _sprites.values) {
      img.dispose();
    }
    _sprites.clear();
  }

  static ui.Image _bakeSprite(Color color) {
    const half = _dim * 0.5;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()
      ..shader = ui.Gradient.radial(
        const Offset(half, half),
        half,
        [
          color.withValues(alpha: 1.0),
          color.withValues(alpha: 0.45),
          Colors.transparent,
        ],
        _stops,
      );
    canvas.drawCircle(const Offset(half, half), half, paint);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(_dim, _dim);
    picture.dispose();
    return image;
  }
}

void _drawEllipticalMist(
  Canvas canvas,
  Paint paint,
  Offset center,
  double rx,
  double ry,
  Color color,
  double alpha,
) {
  if (alpha <= 0.002 || rx <= 0 || ry <= 0) return;
  final sprite = MistSpriteCache.spriteFor(color);
  paint
    ..filterQuality = FilterQuality.low
    ..color = Color.fromRGBO(255, 255, 255, alpha.clamp(0.0, 1.0));
  canvas.drawImageRect(
    sprite,
    const Rect.fromLTWH(0, 0, 128, 128),
    Rect.fromCenter(center: center, width: rx * 2, height: ry * 2),
    paint,
  );
}
