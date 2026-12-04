import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';
import '../providers/codex_providers.dart';
import 'codex_ambient_shell.dart';
import '../models/artifact.dart';
import 'codex_page_transition.dart';
import 'codex_rich_text.dart';

/// Builds a cached arcane book-page-turn route with 3D leaf unfold, runic
/// seam sweep, and RepaintBoundary/TickerMode optimization.
PageRoute<T> buildCodexSlideRoute<T>(
  Widget page, {
  Duration duration = const Duration(milliseconds: 300),
  Duration reverseDuration = const Duration(milliseconds: 260),
}) {
  return PageRouteBuilder<T>(
    transitionDuration: duration,
    reverseTransitionDuration: reverseDuration,
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }
      return CodexPageTurnTransition(
        animation: animation,
        secondaryAnimation: secondaryAnimation,
        child: child,
      );
    },
  );
}

void showCodexToast(BuildContext context, String message) {
  final p = context.codex;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.textPrimary,
        elevation: 0,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 2),
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: CodexTypography.button(p.background),
        ),
      ),
    );
}

class CodexChip extends StatefulWidget {
  const CodexChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;

  @override
  State<CodexChip> createState() => _CodexChipState();
}

class _CodexChipState extends State<CodexChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final bg = widget.selected
        ? p.accent
        : (_hovered ? p.pillSurface : p.surface.withValues(alpha: 0.85));
    final border = widget.selected
        ? p.accent
        : (_hovered ? p.accent.withValues(alpha: 0.55) : p.border);
    final fg = widget.selected ? p.onAccent : p.textPrimary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.dotColor != null) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: widget.dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(widget.label, style: CodexTypography.chip(fg)),
            ],
          ),
        ),
      ),
    );
  }
}

class CodexTruthPointsBadge extends StatelessWidget {
  const CodexTruthPointsBadge({super.key, required this.truthPoints});

  final int truthPoints;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.accent.withValues(alpha: 0.5)),
      ),
      child: Text(
        '✦ $truthPoints TP',
        style: CodexTypography.chip(p.accent),
      ),
    );
  }
}

class CodexButton extends StatefulWidget {
  const CodexButton({
    super.key,
    required this.label,
    required this.onTap,
    this.filled = true,
    this.mutedOutline = false,
    this.dangerOutline = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool filled;
  final bool mutedOutline;
  final bool dangerOutline;

  @override
  State<CodexButton> createState() => _CodexButtonState();
}

class _CodexButtonState extends State<CodexButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final borderColor = widget.dangerOutline
        ? p.danger
        : widget.mutedOutline
        ? (_hovered ? p.accent.withValues(alpha: 0.65) : p.border)
        : p.accent;
    final textColor = widget.filled
        ? p.onAccent
        : widget.dangerOutline
        ? p.danger
        : widget.mutedOutline
        ? (_hovered ? p.textPrimary : p.textMuted)
        : p.accent;
    final bgColor = widget.filled
        ? (_hovered ? Color.lerp(p.accent, Colors.white, 0.10)! : p.accent)
        : (_hovered ? borderColor.withValues(alpha: 0.10) : Colors.transparent);

    return MouseRegion(
      cursor: widget.onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: double.infinity,
          padding: const EdgeInsets.all(11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borderColor),
          ),
          child: Text(widget.label, style: CodexTypography.button(textColor)),
        ),
      ),
    );
  }
}

class CodexIconPillButton extends StatefulWidget {
  const CodexIconPillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.active = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool active;
  final bool compact;

  @override
  State<CodexIconPillButton> createState() => _CodexIconPillButtonState();
}

class _CodexIconPillButtonState extends State<CodexIconPillButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 8 : 11,
            vertical: widget.compact ? 4 : 6,
          ),
          decoration: BoxDecoration(
            color: widget.active
                ? p.accent
                : (_hovered ? p.pillSurface : p.surface.withValues(alpha: 0.86)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.active
                  ? p.accent
                  : (_hovered ? p.accent.withValues(alpha: 0.55) : p.border),
            ),
          ),
          child: Text(
            widget.label,
            style: (widget.compact
                ? CodexTypography.chip(
                    widget.active ? p.onAccent : p.textPrimary,
                  )
                : CodexTypography.body(
                    widget.active ? p.onAccent : p.textPrimary,
                  )),
          ),
        ),
      ),
    );
  }
}

class ArtifactCard extends StatefulWidget {
  const ArtifactCard({
    super.key,
    required this.artifact,
    required this.onTap,
  });

  final Artifact artifact;
  final VoidCallback onTap;

  @override
  State<ArtifactCard> createState() => _ArtifactCardState();
}

class _ArtifactCardState extends State<ArtifactCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final art = widget.artifact;
    final isDark = p.mode == CodexThemeMode.dark;
    final classColor = art.anomalyClassColor;

    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  p.surface.withValues(alpha: isDark ? 0.86 : 0.94),
                  Color.lerp(
                    p.surface,
                    classColor,
                    _hovered ? 0.11 : 0.05,
                  )!.withValues(alpha: isDark ? 0.88 : 0.94),
                ],
              ),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _hovered
                    ? Color.lerp(p.border, classColor, 0.55)!
                    : p.border,
              ),
              boxShadow: _hovered
                  ? [
                      BoxShadow(
                        color: classColor.withValues(
                          alpha: isDark ? 0.18 : 0.10,
                        ),
                        blurRadius: 16,
                        spreadRadius: 0.5,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: classColor,
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(7),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(17, 13, 13, 13),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              art.bracketedCode,
                              style: CodexTypography.artifactId(p.accent),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            flex: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: classColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: classColor.withValues(alpha: 0.5),
                                ),
                              ),
                              child: Text(
                                art.anomalyClassDisplay,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CodexTypography.badge(classColor),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        art.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CodexTypography.cardTitle(p.textPrimary),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: CodexRichText(
                                    content:
                                        'Discovered in ${art.historicalOrigin}',
                                    baseFontSize: 11.5,
                                    baseColorOverride: p.textMuted,
                                    maxLines: 1,
                                    maxScaleFactor: 1.12,
                                  ),
                                ),
                                if (art.isOfficialCanon) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.pillSurface,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: p.accent),
                                    ),
                                    child: Text(
                                      'Canon',
                                      style: CodexTypography.badge(p.accent),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          CodexVoteCountsPillRow(
                            upvotes: art.upvotes,
                            downvotes: art.downvotes,
                          ),
                        ],
                      ),
                    ],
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

/// Renders separated upvote (`▲`) and downvote (`▼`) count pills so users can
/// see positive and negative community feedback independently.
class CodexVoteCountsPillRow extends StatelessWidget {
  const CodexVoteCountsPillRow({
    super.key,
    required this.upvotes,
    required this.downvotes,
  });

  final int upvotes;
  final int downvotes;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final upColor = upvotes > 0 ? AnomalyClass.beneficial.color : p.textMuted;
    final downColor = downvotes > 0 ? p.danger : p.textMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _VoteCountBadge(
          label: '▲ $upvotes',
          textColor: upColor,
          backgroundColor: p.pillSurface,
          borderColor: upvotes > 0
              ? AnomalyClass.beneficial.color.withValues(alpha: 0.45)
              : p.border.withValues(alpha: 0.5),
        ),
        const SizedBox(width: 6),
        _VoteCountBadge(
          label: '▼ $downvotes',
          textColor: downColor,
          backgroundColor: p.pillSurface,
          borderColor: downvotes > 0
              ? p.danger.withValues(alpha: 0.45)
              : p.border.withValues(alpha: 0.5),
        ),
      ],
    );
  }
}

class _VoteCountBadge extends StatelessWidget {
  const _VoteCountBadge({
    required this.label,
    required this.textColor,
    required this.backgroundColor,
    required this.borderColor,
  });

  final String label;
  final Color textColor;
  final Color backgroundColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Text(label, style: CodexTypography.chip(textColor)),
    );
  }
}

/// Displays a relic illustration without distorting or over-cropping its
/// natural aspect ratio while bounding vertical height cleanly.
class CodexIllustrationFrame extends StatelessWidget {
  const CodexIllustrationFrame({
    super.key,
    required this.child,
    this.maxHeight = 320,
    this.onTap,
    this.borderColor,
    this.showBorder = true,
    this.backgroundColor,
    this.fitCover = false,
  });

  final Widget child;
  final double maxHeight;
  final VoidCallback? onTap;
  final Color? borderColor;
  final bool showBorder;
  final Color? backgroundColor;
  final bool fitCover;

  static ({Color? borderColor, bool showBorder}) resolveFrameStyle(
    CodexPalette p,
    ArtifactImageFrameStyle frame,
    Color anomalyColor,
  ) => switch (frame) {
    ArtifactImageFrameStyle.gold => (
      borderColor: p.accent.withValues(alpha: 0.78),
      showBorder: true,
    ),
    ArtifactImageFrameStyle.anomaly => (
      borderColor: anomalyColor.withValues(alpha: 0.85),
      showBorder: true,
    ),
    ArtifactImageFrameStyle.crimson ||
    ArtifactImageFrameStyle.classified => (
      borderColor: p.danger.withValues(alpha: 0.85),
      showBorder: true,
    ),
    ArtifactImageFrameStyle.minimal => (borderColor: null, showBorder: false),
  };

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final frame = Container(
      width: double.infinity,
      constraints: BoxConstraints(
        minHeight: fitCover ? maxHeight : 120,
        maxHeight: maxHeight,
      ),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: backgroundColor ?? (showBorder ? p.surface : Colors.transparent),
        borderRadius: BorderRadius.circular(6),
        border: showBorder
            ? Border.all(
                color: borderColor ?? p.accent.withValues(alpha: 0.78),
              )
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: fitCover
            ? SizedBox(
                width: double.infinity,
                height: maxHeight,
                child: child,
              )
            : Center(child: child),
      ),
    );

    if (onTap == null) return frame;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            frame,
            Padding(
              padding: const EdgeInsets.all(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: p.background.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.zoom_in, size: 13, color: p.accent),
                    const SizedBox(width: 4),
                    Text('Inspect', style: CodexTypography.badge(p.textPrimary)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CorruptedVisionFallback extends StatelessWidget {
  const CorruptedVisionFallback({
    super.key,
    this.height = 150,
    this.caption,
  });

  final double height;
  final String? caption;

  static const defaultCaption =
      '[VISION FRAGMENT CORRUPTED]\nVISUAL DATA REDACTED';

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final trimmed = caption?.trim();
    final label = (trimmed != null && trimmed.isNotEmpty)
        ? trimmed
        : defaultCaption;
    return Container(
      height: height,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.border),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(
              11,
              (i) => Container(
                height: 4,
                width: double.infinity,
                color: p.border.withValues(alpha: i.isEven ? 0.35 : 0.15),
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: p.background.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: p.danger.withValues(alpha: 0.7)),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: CodexTypography.fallbackCaption(p.danger),
            ),
          ),
        ],
      ),
    );
  }
}

/// Veils a classified relic illustration behind Level 5+ clearance until
/// tapped/revealed by a Level 5+ user.
class CodexClassifiedImageVeil extends StatefulWidget {
  const CodexClassifiedImageVeil({
    super.key,
    required this.child,
    required this.viewerLevel,
    this.onRevealedInspect,
  });

  final Widget child;
  final int viewerLevel;
  final VoidCallback? onRevealedInspect;

  @override
  State<CodexClassifiedImageVeil> createState() =>
      _CodexClassifiedImageVeilState();
}

class _CodexClassifiedImageVeilState extends State<CodexClassifiedImageVeil> {
  bool _revealed = false;

  bool get _canReveal => widget.viewerLevel >= 5;
  bool get _isRevealed => _revealed && _canReveal;

  @override
  void didUpdateWidget(covariant CodexClassifiedImageVeil oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_revealed && !_canReveal) _revealed = false;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    if (_isRevealed) {
      return Stack(
        alignment: Alignment.topLeft,
        children: [
          GestureDetector(
            onTap: widget.onRevealedInspect,
            child: widget.child,
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: GestureDetector(
              onTap: () => setState(() => _revealed = false),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: p.background.withValues(alpha: 0.84),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: AnomalyClass.beneficial.color.withValues(alpha: 0.7),
                  ),
                ),
                child: Text(
                  '🔓 DECLASSIFIED · LV.5+ (TAP TO SEAL)',
                  style: CodexTypography.badge(AnomalyClass.beneficial.color),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          if (!_canReveal) {
            showCodexToast(
              context,
              'Clearance Level 5+ required to reveal classified visual.',
            );
            return;
          }
          setState(() => _revealed = true);
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: widget.child,
            ),
            Positioned.fill(
              child: Container(color: p.background.withValues(alpha: 0.62)),
            ),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: p.surface.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: p.danger.withValues(alpha: 0.85)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _canReveal
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                    size: 18,
                    color: p.danger,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _canReveal
                        ? '[CLASSIFIED VISUAL · LV.5+ VERIFIED]\nTAP TO DECLASSIFY'
                        : '[CLASSIFIED VISUAL]\nLEVEL 5+ CLEARANCE REQUIRED',
                    textAlign: TextAlign.center,
                    style: CodexTypography.fallbackCaption(p.danger),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showTruthGateDialog(
  BuildContext context, {
  required VoidCallback onSignUp,
  required VoidCallback onSignIn,
}) {
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Truth Gate',
    barrierColor: Colors.transparent,
    pageBuilder: (ctx, _, _) {
      final p = ctx.codex;
      return Material(
        color: Colors.transparent,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: () => Navigator.of(ctx).pop(),
              child: CodexRenderModeScope.isPerformanceMode(ctx)
                  ? Container(color: p.background.withValues(alpha: 0.92))
                  : BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
                      child: Container(
                        color: p.background.withValues(alpha: 0.84),
                      ),
                    ),
            ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: p.surface.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: p.danger.withValues(alpha: 0.85)),
                      boxShadow: [
                        BoxShadow(
                          color: p.danger.withValues(alpha: 0.24),
                          blurRadius: 28,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Image.asset(
                          'assets/images/codexlogo.png',
                          width: 48,
                          height: 48,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Text(
                            '⚠',
                            style: TextStyle(fontSize: 28, color: p.accent),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'THOU SHALL NOT SEE BEYOND',
                          textAlign: TextAlign.center,
                          style: CodexTypography.warningHeading(p.danger),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Please sign up or log in to read archive logs.',
                          textAlign: TextAlign.center,
                          style: CodexTypography.body(p.textMuted),
                        ),
                        const SizedBox(height: 16),
                        CodexButton(
                          label: 'Sign up to receive The Mark',
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onSignUp();
                          },
                        ),
                        const SizedBox(height: 8),
                        CodexButton(
                          label: 'Sign in to existing account',
                          filled: false,
                          onTap: () {
                            Navigator.of(ctx).pop();
                            onSignIn();
                          },
                        ),
                        const SizedBox(height: 8),
                        CodexButton(
                          label: 'Back to archive',
                          filled: false,
                          mutedOutline: true,
                          onTap: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class CodexReaderToolbar extends StatelessWidget {
  const CodexReaderToolbar({
    super.key,
    required this.activeMode,
    required this.onDecreaseFont,
    required this.onIncreaseFont,
    required this.onSelectMode,
    this.sceneActive,
    this.onToggleScene,
  });

  final CodexThemeMode activeMode;
  final VoidCallback onDecreaseFont;
  final VoidCallback onIncreaseFont;
  final ValueChanged<CodexThemeMode> onSelectMode;
  final bool? sceneActive;
  final VoidCallback? onToggleScene;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: p.pillSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ToolbarItem(label: 'A−', active: false, onTap: onDecreaseFont),
            _ToolbarItem(label: 'A+', active: false, onTap: onIncreaseFont),
            if (onToggleScene != null)
              _ToolbarItem(
                label: '✦ Scene',
                active: sceneActive ?? true,
                onTap: onToggleScene!,
              ),
            _ToolbarItem(
              label: 'Dark',
              active: activeMode == CodexThemeMode.dark,
              onTap: () => onSelectMode(CodexThemeMode.dark),
            ),
            _ToolbarItem(
              label: 'Light',
              active: activeMode == CodexThemeMode.light,
              onTap: () => onSelectMode(CodexThemeMode.light),
            ),
            _ToolbarItem(
              label: 'Papyrus',
              active: activeMode == CodexThemeMode.papyrus,
              onTap: () => onSelectMode(CodexThemeMode.papyrus),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolbarItem extends StatelessWidget {
  const _ToolbarItem({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: active ? p.accent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: CodexTypography.dossierLabel(
            active ? p.onAccent : p.textPrimary,
            active: active,
          ),
        ),
      ),
    );
  }
}

/// Triggers browser download of the latest signed Android APK when running on web.
void launchCodexMobileApkDownload(BuildContext context, WidgetRef ref) {
  final started = ref.read(codexApkDownloaderProvider)();
  showCodexToast(
    context,
    started
        ? 'Downloading Codex Catalogue Mobile APK…'
        : 'APK download is available from GitHub Releases.',
  );
}

/// Web-only Dashboard card promoting direct Android APK installation.
class CodexMobileDownloadCard extends ConsumerWidget {
  const CodexMobileDownloadCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(codexIsWebProvider)) {
      return const SizedBox.shrink();
    }
    final p = context.codex;
    return CodexSectionCard(
      padding: const EdgeInsets.all(15),
      showGlow: false,
      borderColor: p.accent.withValues(alpha: 0.38),
      child: LayoutBuilder(
        builder: (context, box) {
          final isNarrow = box.maxWidth < 460;
          final info = Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.accent.withValues(alpha: 0.35)),
                ),
                child: Icon(
                  Icons.download_for_offline_outlined,
                  size: 19,
                  color: p.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mobile Version (Android APK)',
                      style: CodexTypography.button(p.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Install the standalone Android app for offline Vault reading.',
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          );
          final cta = CodexIconPillButton(
            label: '⇩ Download Mobile Version',
            active: true,
            onTap: () => launchCodexMobileApkDownload(context, ref),
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: cta),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 12),
              cta,
            ],
          );
        },
      ),
    );
  }
}
