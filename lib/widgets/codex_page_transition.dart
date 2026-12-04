import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';

/// Pre-bakes the luminous arcane spine-seam ribbon, sigil crest, and Elder
/// Futhark rune sprites into GPU [ui.Image] textures so page transitions perform
/// only lightweight `drawImageRect` blits.
abstract final class PageTransitionCache {
  static const _runes = <String>[
    'ᛏ',
    'ᚱ',
    'ᚢ',
    'ᚦ',
    'ᛁ',
    'ᛋ',
    'ᚨ',
    'ᛒ',
    'ᛟ',
    'ᛚ',
  ];

  static final Map<CodexThemeMode, PageTransitionBundle> _bundles = {};

  static bool isWarmedFor(CodexThemeMode mode) => _bundles.containsKey(mode);

  static void warmUp(CodexPalette palette) {
    _bundles.putIfAbsent(palette.mode, () => _bakeBundle(palette));
  }

  static PageTransitionBundle bundleFor(CodexPalette palette) =>
      _bundles.putIfAbsent(palette.mode, () => _bakeBundle(palette));

  static void clear() {
    for (final bundle in _bundles.values) {
      bundle.dispose();
    }
    _bundles.clear();
  }

  static PageTransitionBundle _bakeBundle(CodexPalette palette) {
    final isDark = palette.mode == CodexThemeMode.dark;
    final gold = palette.accent;
    final violet = AnomalyClass.cursed.color;

    // 1. Combined fold shadow + luminous vertical edge shimmer (96 x 256)
    const sweepW = 96;
    const sweepH = 256;
    const sweepRect = Rect.fromLTWH(0, 0, 96, 256);
    final sweepRec = ui.PictureRecorder();
    final sweepCanvas = Canvas(sweepRec);

    sweepCanvas.drawRect(
      sweepRect,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 128),
          const Offset(96, 128),
          [
            Colors.transparent,
            Colors.black.withValues(alpha: isDark ? 0.34 : 0.16),
            violet.withValues(alpha: isDark ? 0.24 : 0.14),
            gold.withValues(alpha: isDark ? 0.56 : 0.42),
            violet.withValues(alpha: isDark ? 0.16 : 0.10),
            Colors.transparent,
          ],
          const [0.0, 0.26, 0.44, 0.54, 0.72, 1.0],
        ),
    );
    sweepCanvas.saveLayer(sweepRect, Paint()..blendMode = BlendMode.dstIn);
    sweepCanvas.drawRect(
      sweepRect,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(48, 0),
          const Offset(48, 256),
          const [
            Colors.transparent,
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          const [0.0, 0.14, 0.86, 1.0],
        ),
    );
    sweepCanvas.restore();
    final sweepPic = sweepRec.endRecording();
    final seamSweepImage = sweepPic.toImageSync(sweepW, sweepH);
    sweepPic.dispose();

    // 2. Rotating arcane sigil crest (160 x 160)
    const sigilDim = 160;
    const sigilCenter = Offset(80, 80);
    final sigilRec = ui.PictureRecorder();
    final sigilCanvas = Canvas(sigilRec);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = gold.withValues(alpha: isDark ? 0.50 : 0.38);
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = violet.withValues(alpha: isDark ? 0.54 : 0.38);
    sigilCanvas.drawCircle(sigilCenter, 70, ringPaint);
    sigilCanvas.drawCircle(sigilCenter, 55, innerPaint);
    sigilCanvas.drawCircle(sigilCenter, 32, ringPaint);

    for (var i = 0; i < 16; i++) {
      final a = i * math.pi * 2 / 16;
      final dx = math.cos(a);
      final dy = math.sin(a);
      final rIn = i.isEven ? 55.0 : 61.0;
      sigilCanvas.drawLine(
        Offset(sigilCenter.dx + dx * rIn, sigilCenter.dy + dy * rIn),
        Offset(sigilCenter.dx + dx * 70, sigilCenter.dy + dy * 70),
        i.isEven ? ringPaint : innerPaint,
      );
    }
    final sigilPic = sigilRec.endRecording();
    final sigilCrestImage = sigilPic.toImageSync(sigilDim, sigilDim);
    sigilPic.dispose();

    // 3. Pre-baked glowing Elder Futhark rune sprites (40 x 40 each)
    const runeDim = 40;
    const runeCenter = Offset(20, 20);
    final runeSprites = <ui.Image>[];
    for (var i = 0; i < _runes.length; i++) {
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      final color = i.isEven ? gold : violet;
      c.drawCircle(
        runeCenter,
        16,
        Paint()
          ..shader = ui.Gradient.radial(
            runeCenter,
            16,
            [
              color.withValues(alpha: isDark ? 0.32 : 0.20),
              Colors.transparent,
            ],
            const [0.0, 1.0],
          ),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: _runes[i],
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: Color.lerp(color, Colors.white, isDark ? 0.30 : 0.0)!,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        c,
        Offset(runeCenter.dx - tp.width * 0.5, runeCenter.dy - tp.height * 0.5),
      );
      tp.dispose();
      final pic = rec.endRecording();
      runeSprites.add(pic.toImageSync(runeDim, runeDim));
      pic.dispose();
    }

    return PageTransitionBundle(
      seamSweepImage: seamSweepImage,
      sigilCrestImage: sigilCrestImage,
      runeSprites: List.unmodifiable(runeSprites),
    );
  }
}

class PageTransitionBundle {
  const PageTransitionBundle({
    required this.seamSweepImage,
    required this.sigilCrestImage,
    required this.runeSprites,
  });

  final ui.Image seamSweepImage;
  final ui.Image sigilCrestImage;
  final List<ui.Image> runeSprites;

  Rect get sweepSrc => Rect.fromLTWH(
    0,
    0,
    seamSweepImage.width.toDouble(),
    seamSweepImage.height.toDouble(),
  );
  Rect get sigilSrc => Rect.fromLTWH(
    0,
    0,
    sigilCrestImage.width.toDouble(),
    sigilCrestImage.height.toDouble(),
  );

  void dispose() {
    seamSweepImage.dispose();
    sigilCrestImage.dispose();
    for (final img in runeSprites) {
      img.dispose();
    }
  }
}

/// Smooth, persistent GPU-composited slide + phase transition with zero
/// widget-tree swapping across forward push and reverse pop.
class CodexBookLeafTransform extends StatefulWidget {
  const CodexBookLeafTransform({
    super.key,
    required this.animation,
    required this.isIncoming,
    required this.direction,
    required this.child,
    this.fadeOutgoing = true,
  });

  final Animation<double> animation;
  final bool isIncoming;
  final double direction;
  final bool fadeOutgoing;
  final Widget child;

  @override
  State<CodexBookLeafTransform> createState() => _CodexBookLeafTransformState();
}

class _CodexBookLeafTransformState extends State<CodexBookLeafTransform> {
  late CurvedAnimation _slideCurve;
  late CurvedAnimation _fadeCurve;
  late Animation<Offset> _slideAnim;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _initAnimations();
  }

  void _initAnimations() {
    if (widget.isIncoming) {
      _slideCurve = CurvedAnimation(
        parent: widget.animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      _fadeCurve = CurvedAnimation(
        parent: widget.animation,
        curve: Curves.easeOut,
        reverseCurve: Curves.easeIn,
      );
      _slideAnim = Tween<Offset>(
        begin: Offset(widget.direction * 0.20, 0.0),
        end: Offset.zero,
      ).animate(_slideCurve);
      _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(_fadeCurve);
    } else {
      _slideCurve = CurvedAnimation(
        parent: widget.animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      _fadeCurve = CurvedAnimation(
        parent: widget.animation,
        curve: Curves.easeOut,
        reverseCurve: Curves.easeIn,
      );
      _slideAnim = Tween<Offset>(
        begin: Offset.zero,
        end: Offset(-widget.direction * 0.08, 0.0),
      ).animate(_slideCurve);
      _fadeAnim = widget.fadeOutgoing
          ? Tween<double>(begin: 1.0, end: 0.0).animate(_fadeCurve)
          : const AlwaysStoppedAnimation<double>(1.0);
    }
  }

  void _disposeCurves() {
    _slideCurve.dispose();
    _fadeCurve.dispose();
  }

  @override
  void didUpdateWidget(covariant CodexBookLeafTransform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation ||
        oldWidget.isIncoming != widget.isIncoming ||
        oldWidget.direction != widget.direction ||
        oldWidget.fadeOutgoing != widget.fadeOutgoing) {
      _disposeCurves();
      _initAnimations();
    }
  }

  @override
  void dispose() {
    _disposeCurves();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final boundary = RepaintBoundary(child: widget.child);
    final slid = SlideTransition(position: _slideAnim, child: boundary);
    if (!widget.isIncoming && !widget.fadeOutgoing) return slid;
    return FadeTransition(opacity: _fadeAnim, child: slid);
  }
}

/// Persistent route-level transition used by [buildCodexSlideRoute].
/// Keeps `RepaintBoundary`, `SlideTransition`, and `FadeTransition` stably
/// mounted across both push (`forward`) and back (`reverse`) so popping back
/// animates the cached page layer immediately without rebuilding.
class CodexPageTurnTransition extends StatefulWidget {
  const CodexPageTurnTransition({
    super.key,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  State<CodexPageTurnTransition> createState() =>
      _CodexPageTurnTransitionState();
}

class _CodexPageTurnTransitionState extends State<CodexPageTurnTransition> {
  late CurvedAnimation _inSlideCurve;
  late CurvedAnimation _inFadeCurve;
  late CurvedAnimation _outSlideCurve;
  late CurvedAnimation _outFadeCurve;

  late Animation<Offset> _inSlide;
  late Animation<double> _inFade;
  late Animation<Offset> _outSlide;
  late Animation<double> _outFade;
  bool _tickersEnabled = true;

  @override
  void initState() {
    super.initState();
    _initCurves();
    _syncTickerState();
    widget.animation.addStatusListener(_onStatus);
    widget.secondaryAnimation.addStatusListener(_onStatus);
  }

  void _initCurves() {
    _inSlideCurve = CurvedAnimation(
      parent: widget.animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _inFadeCurve = CurvedAnimation(
      parent: widget.animation,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
      reverseCurve: const Interval(0.0, 0.70, curve: Curves.easeIn),
    );
    _outSlideCurve = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _outFadeCurve = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
      reverseCurve: const Interval(0.0, 0.65, curve: Curves.easeIn),
    );

    _inSlide = Tween<Offset>(
      begin: const Offset(0.22, 0.0),
      end: Offset.zero,
    ).animate(_inSlideCurve);
    _inFade = Tween<double>(begin: 0.0, end: 1.0).animate(_inFadeCurve);

    _outSlide = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.08, 0.0),
    ).animate(_outSlideCurve);
    _outFade = Tween<double>(begin: 1.0, end: 0.0).animate(_outFadeCurve);
  }

  void _syncTickerState() {
    final active =
        widget.animation.status == AnimationStatus.forward ||
        widget.animation.status == AnimationStatus.reverse ||
        widget.secondaryAnimation.status == AnimationStatus.forward ||
        widget.secondaryAnimation.status == AnimationStatus.reverse;
    _tickersEnabled = !active;
  }

  void _onStatus(AnimationStatus _) {
    final active =
        widget.animation.status == AnimationStatus.forward ||
        widget.animation.status == AnimationStatus.reverse ||
        widget.secondaryAnimation.status == AnimationStatus.forward ||
        widget.secondaryAnimation.status == AnimationStatus.reverse;
    final next = !active;
    if (next != _tickersEnabled && mounted) {
      setState(() => _tickersEnabled = next);
    }
  }

  void _disposeCurves() {
    _inSlideCurve.dispose();
    _inFadeCurve.dispose();
    _outSlideCurve.dispose();
    _outFadeCurve.dispose();
  }

  @override
  void didUpdateWidget(covariant CodexPageTurnTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_onStatus);
      widget.animation.addStatusListener(_onStatus);
    }
    if (oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      oldWidget.secondaryAnimation.removeStatusListener(_onStatus);
      widget.secondaryAnimation.addStatusListener(_onStatus);
    }
    if (oldWidget.animation != widget.animation ||
        oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      _disposeCurves();
      _initCurves();
    }
    _syncTickerState();
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    widget.secondaryAnimation.removeStatusListener(_onStatus);
    _disposeCurves();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final page = TickerMode(
      enabled: _tickersEnabled,
      child: RepaintBoundary(child: widget.child),
    );

    final incomingWithSeam = Stack(
      fit: StackFit.expand,
      children: [
        page,
        Positioned(
          left: -18,
          top: 0,
          bottom: 0,
          width: 44,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: ArcaneEdgeShimmerPainter(
                  progress: widget.animation,
                  palette: p,
                ),
              ),
            ),
          ),
        ),
      ],
    );

    return SlideTransition(
      position: _outSlide,
      child: FadeTransition(
        opacity: _outFade,
        child: SlideTransition(
          position: _inSlide,
          child: FadeTransition(
            opacity: _inFade,
            child: incomingWithSeam,
          ),
        ),
      ),
    );
  }
}

/// Delicate GPU-blitted arcane gold/violet light shimmer riding along the
/// leading edge of a turning page (`sin(t * pi)` alpha, 1 draw call).
class ArcaneEdgeShimmerPainter extends CustomPainter {
  ArcaneEdgeShimmerPainter({
    required this.progress,
    required this.palette,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final CodexPalette palette;

  final Paint _paint = Paint()..filterQuality = FilterQuality.low;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final envelope = math.sin(progress.value.clamp(0.0, 1.0) * math.pi);
    if (envelope <= 0.01) return;

    final bundle = PageTransitionCache.bundleFor(palette);
    _paint.color = Color.fromRGBO(255, 255, 255, envelope * 0.85);
    canvas.drawImageRect(
      bundle.seamSweepImage,
      bundle.sweepSrc,
      Offset.zero & size,
      _paint,
    );
  }

  @override
  bool shouldRepaint(covariant ArcaneEdgeShimmerPainter oldDelegate) =>
      oldDelegate.palette != palette;
}

/// Lightweight tab sweep painter for [_SlidingTabViewport].
class ArcanePageSweepPainter extends CustomPainter {
  ArcanePageSweepPainter({
    required this.progress,
    required this.direction,
    required this.palette,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final double direction;
  final CodexPalette palette;

  final Paint _ribbonPaint = Paint()..filterQuality = FilterQuality.low;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rawT = progress.value.clamp(0.0, 1.0);
    final envelope = math.sin(rawT * math.pi).clamp(0.0, 1.0);
    if (envelope <= 0.01) return;

    final bundle = PageTransitionCache.bundleFor(palette);
    final seamT = Curves.easeOutCubic.transform(rawT);
    final seamX = direction >= 0
        ? size.width * (1.0 - seamT)
        : size.width * seamT;

    const ribbonHalfW = 36.0;
    _ribbonPaint.color = Color.fromRGBO(255, 255, 255, envelope * 0.72);
    canvas.drawImageRect(
      bundle.seamSweepImage,
      bundle.sweepSrc,
      Rect.fromLTRB(
        seamX - ribbonHalfW,
        0,
        seamX + ribbonHalfW,
        size.height,
      ),
      _ribbonPaint,
    );
  }

  @override
  bool shouldRepaint(covariant ArcanePageSweepPainter oldDelegate) =>
      oldDelegate.direction != direction || oldDelegate.palette != palette;
}
