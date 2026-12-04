import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';
import '../models/codex_backdrop_style.dart';
import 'codex_backdrop_painters.dart';

bool get _isWidgetTestBinding =>
    WidgetsBinding.instance.runtimeType.toString().contains('Test');

class CodexRenderModeScope extends InheritedWidget {
  const CodexRenderModeScope({
    super.key,
    required this.safeMode,
    required this.performanceMode,
    required super.child,
  });

  final bool safeMode;
  final bool performanceMode;

  static ({bool safeMode, bool performanceMode}) of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<CodexRenderModeScope>();
    return (
      safeMode: scope?.safeMode ?? false,
      performanceMode: scope?.performanceMode ?? false,
    );
  }

  /// True when photosensitive/flashing effects should be suppressed.
  static bool isSafeMode(BuildContext context) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
      of(context).safeMode;

  /// True when heavy GPU/CPU shaders, particles, and blurs should be skipped.
  static bool isPerformanceMode(BuildContext context) =>
      (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ||
      of(context).performanceMode;

  @override
  bool updateShouldNotify(covariant CodexRenderModeScope oldWidget) =>
      oldWidget.safeMode != safeMode ||
      oldWidget.performanceMode != performanceMode;
}

class CodexBackdropScope extends InheritedWidget {
  const CodexBackdropScope({
    super.key,
    required this.style,
    required super.child,
  });

  final CodexBackdropStyle style;

  static CodexBackdropStyle? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CodexBackdropScope>()?.style;

  @override
  bool updateShouldNotify(covariant CodexBackdropScope oldWidget) =>
      oldWidget.style != style;
}

/// Lightweight ambient background for Dashboard & secondary screens, or an
/// author-customized immersive surrounding when [style] is provided.
class CodexAmbientBackground extends StatelessWidget {
  const CodexAmbientBackground({
    super.key,
    required this.child,
    this.style,
    this.enabled = true,
  });

  final Widget child;
  final CodexBackdropStyle? style;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final activeStyle = (enabled && style != null && style!.isCustomized)
        ? style!
        : null;
    final resolvedPalette = activeStyle?.resolvePalette(p);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: activeStyle != null
                ? _ImmersiveBackdropView(
                    style: activeStyle,
                    palette: resolvedPalette!,
                  )
                : RepaintBoundary(
                    child: CustomPaint(
                      painter: _AmbientBackdropPainter(
                        palette: p,
                        cursedViolet: AnomalyClass.cursed.color,
                      ),
                      size: Size.infinite,
                    ),
                  ),
          ),
        ),
        if (activeStyle != null)
          Theme(
            data: _themeWithPalette(Theme.of(context), resolvedPalette!),
            child: CodexBackdropScope(style: activeStyle, child: child),
          )
        else
          child,
      ],
    );
  }

  ThemeData _themeWithPalette(ThemeData base, CodexPalette palette) {
    final otherExtensions = base.extensions.values
        .where((e) => e is! CodexPalette)
        .toList();
    return base.copyWith(extensions: [...otherExtensions, palette]);
  }
}

class _ImmersiveBackdropView extends StatefulWidget {
  const _ImmersiveBackdropView({required this.style, required this.palette});

  final CodexBackdropStyle style;
  final CodexPalette palette;

  @override
  State<_ImmersiveBackdropView> createState() => _ImmersiveBackdropViewState();
}

class _ImmersiveBackdropViewState extends State<_ImmersiveBackdropView>
    with SingleTickerProviderStateMixin {
  AnimationController? _ctrl;

  Duration _durationForSpeed(double speed) =>
      Duration(milliseconds: (12000 / speed.clamp(0.25, 2.0)).round());

  @override
  void initState() {
    super.initState();
    if (widget.style.effect != CodexBackdropEffect.none) {
      _ctrl = AnimationController(
        vsync: this,
        duration: _durationForSpeed(widget.style.effectSpeed),
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _ImmersiveBackdropView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final needsAnim = widget.style.effect != CodexBackdropEffect.none;
    if (needsAnim && _ctrl == null) {
      _ctrl = AnimationController(
        vsync: this,
        duration: _durationForSpeed(widget.style.effectSpeed),
      );
    } else if (!needsAnim && _ctrl != null) {
      _ctrl!.dispose();
      _ctrl = null;
    } else if (_ctrl != null &&
        widget.style.effectSpeed != oldWidget.style.effectSpeed) {
      _ctrl!.duration = _durationForSpeed(widget.style.effectSpeed);
    }
    _syncAnimation();
  }

  void _syncAnimation() {
    final ctrl = _ctrl;
    if (ctrl == null) return;
    final disabled =
        CodexRenderModeScope.isPerformanceMode(context) || _isWidgetTestBinding;
    if (disabled) {
      ctrl.stop();
      ctrl.value = 0.35;
    } else if (!ctrl.isAnimating) {
      ctrl.repeat();
    }
  }

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(
            painter: CustomBaseBackdropPainter(
              style: widget.style,
              palette: widget.palette,
            ),
            size: Size.infinite,
          ),
        ),
        if (_ctrl != null)
          RepaintBoundary(
            child: CustomPaint(
              painter: BackdropEffectPainter(
                style: widget.style,
                palette: widget.palette,
                progress: _ctrl!,
              ),
              size: Size.infinite,
            ),
          ),
      ],
    ),
  );
}

/// Releases cached ambient backdrop shaders (used on hot reload or memory pressure).
void clearAmbientShaderCache() => _AmbientBackdropPainter.clearShaderCache();

class _AmbientBackdropPainter extends CustomPainter {
  _AmbientBackdropPainter({
    required this.palette,
    required this.cursedViolet,
  });

  final CodexPalette palette;
  final Color cursedViolet;

  static Size? _cachedSize;
  static CodexPalette? _cachedPalette;
  static ui.Shader? _cachedBaseShader;
  static ui.Shader? _cachedGlow1;
  static ui.Shader? _cachedGlow2;
  static ui.Shader? _cachedGlow3;

  static void clearShaderCache() {
    _cachedSize = null;
    _cachedPalette = null;
    _cachedBaseShader?.dispose();
    _cachedBaseShader = null;
    _cachedGlow1?.dispose();
    _cachedGlow1 = null;
    _cachedGlow2?.dispose();
    _cachedGlow2 = null;
    _cachedGlow3?.dispose();
    _cachedGlow3 = null;
  }

  final Paint _paint = Paint();

  void _ensureShaders(Size size) {
    if (_cachedSize == size && _cachedPalette == palette) return;
    clearShaderCache();
    _cachedSize = size;
    _cachedPalette = palette;

    final isDark = palette.mode == CodexThemeMode.dark;
    final baseColors = isDark
        ? const [
            Color(0xFF0A0710),
            Color(0xFF130D1B),
            Color(0xFF120F0B),
            Color(0xFF09060D),
          ]
        : [
            palette.background,
            Color.lerp(palette.background, cursedViolet, 0.05)!,
            palette.surface.withValues(alpha: 0.7),
            palette.background,
          ];

    _cachedBaseShader = ui.Gradient.linear(
      Offset.zero,
      Offset(size.width * 0.45, size.height),
      baseColors,
      const [0.0, 0.35, 0.72, 1.0],
    );

    final mistAlpha = isDark ? 0.14 : 0.07;
    ui.Shader radialFor(Offset center, double radius, Color color) =>
        ui.Gradient.radial(
          center,
          radius,
          [color, color.withValues(alpha: color.a * 0.35), Colors.transparent],
          const [0.0, 0.5, 1.0],
        );

    _cachedGlow1 = radialFor(
      Offset(size.width * 0.12, size.height * 0.10),
      size.shortestSide * 0.48,
      cursedViolet.withValues(alpha: mistAlpha),
    );
    _cachedGlow2 = radialFor(
      Offset(size.width * 0.88, size.height * 0.86),
      size.shortestSide * 0.56,
      const Color(0xFF5D2D91).withValues(alpha: mistAlpha * 1.15),
    );
    _cachedGlow3 = radialFor(
      Offset(size.width * 0.82, size.height * 0.16),
      size.shortestSide * 0.36,
      palette.accent.withValues(alpha: isDark ? 0.06 : 0.05),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    _ensureShaders(size);

    _paint.shader = _cachedBaseShader;
    canvas.drawRect(Offset.zero & size, _paint);

    final r1 = size.shortestSide * 0.48;
    if (r1 > 0) {
      _paint.shader = _cachedGlow1;
      canvas.drawCircle(Offset(size.width * 0.12, size.height * 0.10), r1, _paint);
      _paint.shader = _cachedGlow2;
      canvas.drawCircle(
        Offset(size.width * 0.88, size.height * 0.86),
        size.shortestSide * 0.56,
        _paint,
      );
      _paint.shader = _cachedGlow3;
      canvas.drawCircle(
        Offset(size.width * 0.82, size.height * 0.16),
        size.shortestSide * 0.36,
        _paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientBackdropPainter oldDelegate) =>
      oldDelegate.palette != palette || oldDelegate.cursedViolet != cursedViolet;
}

/// Shared translucent grimoire surface card with subtle arcane edge glow.
class CodexSectionCard extends StatelessWidget {
  const CodexSectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(15),
    this.glowColor,
    this.borderColor,
    this.showGlow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? glowColor;
  final Color? borderColor;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final isDark = p.mode == CodexThemeMode.dark;
    final backdrop = CodexBackdropScope.maybeOf(context);
    final surfaceAlpha = backdrop?.cardOpacity ?? (isDark ? 0.84 : 0.92);
    final effectiveBorder = backdrop != null
        ? (backdrop.cardBorderColor ?? borderColor ?? p.border).withValues(
            alpha: backdrop.cardBorderColor != null || borderColor != null
                ? (borderColor?.a ?? 1.0) * backdrop.cardBorderOpacity
                : p.border.a,
          )
        : (borderColor ?? p.border);
    final effectiveGlow =
        backdrop?.cardGlowColor ?? glowColor ?? AnomalyClass.cursed.color;
    final hideGlow =
        !showGlow ||
        (backdrop != null &&
            backdrop.cardGlowColor == null &&
            backdrop.cardOpacity < 0.08 &&
            backdrop.cardBorderOpacity < 0.08);
    return RepaintBoundary(
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: p.surface.withValues(alpha: surfaceAlpha),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: effectiveBorder),
          boxShadow: hideGlow
              ? null
              : [
                  BoxShadow(
                    color: effectiveGlow.withValues(alpha: isDark ? 0.12 : 0.07),
                    blurRadius: 16,
                    spreadRadius: 0.5,
                  ),
                ],
        ),
        child: child,
      ),
    );
  }
}
