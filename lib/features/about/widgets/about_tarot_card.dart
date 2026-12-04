import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/codex_theme.dart';
import '../../../core/theme/codex_tokens.dart';
import '../about_role_data.dart';

/// Renders a layered tarot illustration from Figma SVG assets inside a square
/// frame of [size] × [size], optionally applying [motionProgress] (`0..1`) for
/// subtle zoom-in parallax and golden aura glow during transitions/detail view.
class AboutTarotIllustration extends StatelessWidget {
  const AboutTarotIllustration({
    super.key,
    required this.role,
    this.size = 132,
    this.motionProgress = 0.0,
  });

  final AboutTarotRoleSpec role;
  final double size;
  final double motionProgress;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final clamped = motionProgress.clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            if (clamped > 0)
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        p.accent.withValues(alpha: 0.18 * clamped),
                        Colors.transparent,
                      ],
                      radius: 0.72,
                    ),
                  ),
                ),
              ),
            for (final layer in role.layers)
              Positioned(
                top: size * layer.top,
                right: size * layer.right,
                bottom: size * layer.bottom,
                left: size * layer.left,
                child: Transform.scale(
                  scale: 1.0 + (layer.parallaxScale * clamped),
                  child: SvgPicture.asset(
                    layer.assetPath,
                    fit: BoxFit.fill,
                    allowDrawingOutsideViewBox: true,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Interactive tarot card matching Figma's 154px dark-gold archival frame.
class AboutTarotCard extends StatefulWidget {
  const AboutTarotCard({
    super.key,
    required this.role,
    required this.onTap,
    this.isAssigned = false,
    this.isSelectable = false,
  });

  final AboutTarotRoleSpec role;
  final VoidCallback onTap;
  final bool isAssigned;
  final bool isSelectable;

  @override
  State<AboutTarotCard> createState() => _AboutTarotCardState();
}

class _AboutTarotCardState extends State<AboutTarotCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final isDark = p.mode == CodexThemeMode.dark;
    final baseBorder = isDark
        ? const Color(0xFF5E4A26)
        : Color.lerp(p.border, p.accent, 0.35)!;
    final activeBorder = widget.isAssigned || _hovered || _pressed
        ? p.accent
        : widget.isSelectable
        ? Color.lerp(baseBorder, p.accent, 0.55)!
        : baseBorder;
    final scale = _pressed
        ? 0.97
        : _hovered
        ? 1.025
        : 1.0;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 154,
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: activeBorder,
                width: widget.isAssigned ? 1.5 : 1.0,
              ),
              boxShadow: widget.isAssigned
                  ? [
                      BoxShadow(
                        color: p.accent.withValues(alpha: 0.24),
                        blurRadius: 18,
                        spreadRadius: 1,
                      ),
                    ]
                  : _hovered || widget.isSelectable
                  ? [
                      BoxShadow(
                        color: p.accent.withValues(
                          alpha: _hovered ? 0.16 : 0.10,
                        ),
                        blurRadius: 14,
                        spreadRadius: _hovered ? 1 : 0,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.role.numeral,
                      textAlign: TextAlign.center,
                      style: CodexTypography.dossierTitle(p.accent).copyWith(
                        fontSize: 10,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Hero(
                      tag: 'about_tarot_${widget.role.id}',
                      flightShuttleBuilder: _tarotHeroShuttle,
                      child: Material(
                        type: MaterialType.transparency,
                        child: AboutTarotIllustration(
                          role: widget.role,
                          size: 132,
                          motionProgress: widget.isAssigned
                              ? 0.55
                              : _hovered
                              ? 0.45
                              : 0.0,
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      widget.role.title,
                      textAlign: TextAlign.center,
                      style: CodexTypography.dossierTitle(p.textPrimary).copyWith(
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
                if (widget.isAssigned || widget.isSelectable)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: widget.isAssigned ? p.accent : p.pillSurface,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: p.accent.withValues(
                            alpha: widget.isAssigned ? 1.0 : 0.75,
                          ),
                        ),
                      ),
                      child: Text(
                        widget.isAssigned ? 'ASSIGNED' : 'CHOOSE',
                        style: CodexTypography.badge(
                          widget.isAssigned ? p.onAccent : p.accent,
                        ).copyWith(fontSize: 8.5, letterSpacing: 0.8),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _tarotHeroShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection flightDirection,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
) {
  final toHero = toHeroContext.widget as Hero;
  final fromHero = fromHeroContext.widget as Hero;
  final target = flightDirection == HeroFlightDirection.push ? toHero : fromHero;
  final curved = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  return AnimatedBuilder(
    animation: curved,
    builder: (context, child) {
      final t = curved.value;
      // Subtle celebratory pulse during the zoom flight; FittedBox prevents
      // intermediate size overflow while interpolating 132px <-> 240px.
      final pulse = 1.0 + (0.045 * (1.0 - (2 * t - 1).abs()));
      return Center(
        child: FittedBox(
          fit: BoxFit.contain,
          child: Transform.scale(
            scale: pulse,
            child: Material(
              type: MaterialType.transparency,
              child: target.child,
            ),
          ),
        ),
      );
    },
  );
}
