import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import '../core/markup/codex_markup.dart';
import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';
import '../features/landing/arcane_backdrop.dart';
import '../models/artifact.dart';
import '../models/codex_backdrop_style.dart';
import '../models/lore_entry.dart';
import 'codex_ambient_shell.dart';
import 'codex_page_transition.dart';

bool get _isWidgetTestBinding =>
    WidgetsBinding.instance.runtimeType.toString().contains('Test');

@immutable
class CodexReadingPortalMetadata {
  const CodexReadingPortalMetadata({
    required this.codeLabel,
    required this.title,
    required this.classificationLabel,
    required this.accentColor,
    this.backdropStyle,
    this.imageUrl,
    this.stagedImageBase64,
    this.rawContents = const [],
    this.hasPendingRevision = false,
    this.initialStatusLabel = 'Unsealing archive dossier...',
    this.mountStatusLabel = 'Attuning reading chamber...',
    this.midStatusLabel = 'Inscribing memory record...',
    this.readyStatusLabel = 'Chamber ready',
  });

  factory CodexReadingPortalMetadata.fromArtifact(Artifact artifact) =>
      CodexReadingPortalMetadata(
        codeLabel: artifact.bracketedCode,
        title: artifact.title,
        classificationLabel: artifact.anomalyClassDisplay,
        accentColor: artifact.anomalyClassColor,
        backdropStyle: artifact.backdropStyle,
        imageUrl: artifact.primaryImageUrl,
        stagedImageBase64: artifact.stagedImageBase64,
        rawContents: [
          artifact.description,
          artifact.adventurerRecoveryNote,
          artifact.chapterContent,
        ],
        hasPendingRevision: artifact.hasPendingRevision,
      );

  factory CodexReadingPortalMetadata.fromLoreEntry(LoreEntry entry) =>
      CodexReadingPortalMetadata(
        codeLabel: '${entry.division.glyph} ${entry.entryCode}',
        title: entry.title,
        classificationLabel: '${entry.division.label} · ${entry.classification}',
        accentColor: entry.classificationColor,
        backdropStyle: entry.backdropStyle,
        rawContents: [entry.summary, entry.dossierContent],
        hasPendingRevision: entry.hasPendingRevision,
      );

  factory CodexReadingPortalMetadata.studio({
    Artifact? artifact,
    LoreEntry? loreEntry,
  }) {
    final isRevision = artifact != null || loreEntry != null;
    final revArt = artifact?.withPendingRevision();
    final revLore = loreEntry?.withPendingRevision();
    return CodexReadingPortalMetadata(
      codeLabel: revArt?.bracketedCode ??
          (revLore != null
              ? '${revLore.division.glyph} ${revLore.entryCode}'
              : 'STUDIO'),
      title: revArt?.title ?? revLore?.title ?? 'Clairvoyance Studio',
      classificationLabel: isRevision
          ? 'Preparing revision workbench'
          : 'New Transcription',
      accentColor: revArt?.anomalyClassColor ??
          revLore?.classificationColor ??
          CodexPalette.dark.accent,
      backdropStyle: revArt?.backdropStyle ?? revLore?.backdropStyle,
      imageUrl: revArt?.primaryImageUrl,
      stagedImageBase64: revArt?.stagedImageBase64,
      rawContents: [
        if (revArt != null) revArt.chapterContent,
        if (revLore != null) revLore.dossierContent,
      ],
      hasPendingRevision:
          (artifact?.hasPendingRevision ?? false) ||
          (loreEntry?.hasPendingRevision ?? false),
      initialStatusLabel: 'Opening Clairvoyance Studio...',
      mountStatusLabel: 'Preparing inkwell & typography...',
      midStatusLabel: 'Loading studio workbench...',
      readyStatusLabel: 'Studio ready',
    );
  }

  final String codeLabel;
  final String title;
  final String classificationLabel;
  final Color accentColor;
  final CodexBackdropStyle? backdropStyle;
  final String? imageUrl;
  final String? stagedImageBase64;
  final List<String> rawContents;
  final bool hasPendingRevision;
  final String initialStatusLabel;
  final String mountStatusLabel;
  final String midStatusLabel;
  final String readyStatusLabel;

  bool get hasHeavyVisuals {
    if (backdropStyle?.isCustomized ?? false) return true;
    if (imageUrl != null && imageUrl!.isNotEmpty) return true;
    if (stagedImageBase64 != null && stagedImageBase64!.isNotEmpty) return true;
    if (hasPendingRevision) return true;
    var totalChars = 0;
    for (final text in rawContents) {
      totalChars += text.length;
      if (text.contains('[fx=')) return true;
    }
    return totalChars > 1200;
  }
}

/// Builds a single-route portal transition that opens a dedicated
/// atmospheric loading screen while pre-warming shaders, images, typography,
/// markup, optional draft/data futures, and offstage layout before revealing.
PageRoute<T> buildCodexReadingRoute<T>({
  required WidgetBuilder builder,
  required CodexReadingPortalMetadata metadata,
  Future<void> Function()? onPreload,
  Duration minimumHold = const Duration(milliseconds: 700),
}) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, _, _) => _CodexReadingPortalHost(
      metadata: metadata,
      minimumHold: minimumHold,
      onPreload: onPreload,
      childBuilder: builder,
    ),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (CodexRenderModeScope.isPerformanceMode(context)) {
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

class _CodexReadingPortalHost extends StatefulWidget {
  const _CodexReadingPortalHost({
    required this.metadata,
    required this.minimumHold,
    this.onPreload,
    required this.childBuilder,
  });

  final CodexReadingPortalMetadata metadata;
  final Duration minimumHold;
  final Future<void> Function()? onPreload;
  final WidgetBuilder childBuilder;

  @override
  State<_CodexReadingPortalHost> createState() =>
      _CodexReadingPortalHostState();
}

class _CodexReadingPortalHostState extends State<_CodexReadingPortalHost>
    with TickerProviderStateMixin {
  late final AnimationController _sealCtrl;
  late final AnimationController _revealCtrl;
  late final CurvedAnimation _revealFadeCurve;
  late final CurvedAnimation _revealScaleCurve;

  Timer? _minHoldTimer;
  Timer? _mountChildTimer;
  bool _childMounted = false;
  bool _preloadDone = false;
  bool _minHoldDone = false;
  bool _revealing = false;
  bool _revealed = false;
  double _progress = 0.18;
  late String _statusLabel = widget.metadata.initialStatusLabel;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _sealCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _revealCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 300),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            _sealCtrl.stop();
            setState(() => _revealed = true);
          }
        });
    _revealFadeCurve = CurvedAnimation(
      parent: _revealCtrl,
      curve: Curves.easeOutCubic,
    );
    _revealScaleCurve = CurvedAnimation(
      parent: _revealCtrl,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final disableAnim =
        CodexRenderModeScope.isPerformanceMode(context) ||
        _isWidgetTestBinding;
    if (!disableAnim) {
      _sealCtrl.repeat();
    } else {
      _sealCtrl.value = 0.35;
    }

    _beginPortalSequence(fastMode: disableAnim);
  }

  void _beginPortalSequence({required bool fastMode}) {
    if (fastMode) {
      _childMounted = true;
      _minHoldDone = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _runPreload(fastMode: true);
      });
      return;
    }

    // Let the portal paint its very first frame smoothly before mounting the
    // heavier target widget tree behind the veil.
    _mountChildTimer = Timer(const Duration(milliseconds: 140), () {
      if (!mounted) return;
      setState(() {
        _childMounted = true;
        _progress = 0.56;
        _statusLabel = widget.metadata.mountStatusLabel;
      });
    });

    _minHoldTimer = Timer(widget.minimumHold, () {
      if (!mounted) return;
      _minHoldDone = true;
      _tryReveal();
    });

    _runPreload(fastMode: false);
  }

  Future<void> _runPreload({required bool fastMode}) async {
    final palette = context.codex;
    final violet = AnomalyClass.cursed.color;

    CodexTheme.warmUpAll();
    CodexTypography.warmUp();
    PageTransitionCache.warmUp(palette);
    ArcaneSealCache.warmUp(palette, violet);

    for (final raw in widget.metadata.rawContents) {
      if (raw.isNotEmpty) {
        CodexMarkup.parse(raw);
      }
    }

    if (widget.onPreload != null) {
      try {
        await widget.onPreload!().timeout(const Duration(milliseconds: 1500));
      } catch (_) {}
    }

    if (!fastMode && mounted) {
      setState(() {
        _progress = 0.78;
        _statusLabel = widget.metadata.midStatusLabel;
      });
    }

    if (!fastMode && mounted) {
      final staged = widget.metadata.stagedImageBase64;
      final url = widget.metadata.imageUrl;
      if (staged != null && staged.isNotEmpty) {
        try {
          final bytes = base64Decode(staged);
          await precacheImage(MemoryImage(bytes), context)
              .timeout(const Duration(milliseconds: 900));
        } catch (_) {}
      } else if (url != null && url.isNotEmpty && mounted) {
        try {
          await precacheImage(CachedNetworkImageProvider(url), context)
              .timeout(const Duration(milliseconds: 1200));
        } catch (_) {}
      }
    }

    if (!mounted) return;
    setState(() {
      _preloadDone = true;
      _progress = 1.0;
      _statusLabel = widget.metadata.readyStatusLabel;
    });
    _tryReveal();
  }

  void _tryReveal({bool allowSkipHold = false}) {
    if (!mounted || _revealing || _revealed || !_preloadDone) return;
    if (!_childMounted) {
      setState(() => _childMounted = true);
    }
    if (!allowSkipHold && !_minHoldDone) return;

    _revealing = true;
    // Wait one post-frame so the newly mounted reading child completes layout
    // and paints behind the veil before we fade the veil away.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _revealed) return;
      if (CodexRenderModeScope.isPerformanceMode(context)) {
        _sealCtrl.stop();
        setState(() => _revealed = true);
        return;
      }
      _revealCtrl.forward(from: 0.0);
    });
  }

  @override
  void dispose() {
    _minHoldTimer?.cancel();
    _mountChildTimer?.cancel();
    _revealFadeCurve.dispose();
    _revealScaleCurve.dispose();
    _sealCtrl.dispose();
    _revealCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = _childMounted
        ? TickerMode(
            enabled: _revealed,
            child: RepaintBoundary(child: widget.childBuilder(context)),
          )
        : const SizedBox.expand();

    if (_revealed) return child;

    final veilOpacity = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(_revealFadeCurve);
    final veilScale = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(_revealScaleCurve);

    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned.fill(
          child: FadeTransition(
            opacity: veilOpacity,
            child: ScaleTransition(
              scale: veilScale,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_preloadDone) _tryReveal(allowSkipHold: true);
                },
                child: _ReadingPortalVeil(
                  metadata: widget.metadata,
                  sealAnimation: _sealCtrl,
                  progress: _progress,
                  statusLabel: _statusLabel,
                  canTapToSkip: _preloadDone && !_minHoldDone,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReadingPortalVeil extends StatelessWidget {
  const _ReadingPortalVeil({
    required this.metadata,
    required this.sealAnimation,
    required this.progress,
    required this.statusLabel,
    required this.canTapToSkip,
  });

  final CodexReadingPortalMetadata metadata;
  final Animation<double> sealAnimation;
  final double progress;
  final String statusLabel;
  final bool canTapToSkip;

  @override
  Widget build(BuildContext context) {
    final basePalette = context.codex;
    final bg = metadata.backdropStyle?.primaryColor ?? basePalette.background;

    return Scaffold(
      backgroundColor: bg,
      body: CodexAmbientBackground(
        style: metadata.backdropStyle,
        child: Builder(
          builder: (innerCtx) {
            final p = innerCtx.codex;
            final accent = metadata.backdropStyle?.isCustomized == true
                ? p.accent
                : metadata.accentColor;

            return SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 170,
                          height: 170,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              ArcaneSealRing(
                                animation: sealAnimation,
                                size: 170,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: p.surface.withValues(alpha: 0.90),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: accent.withValues(alpha: 0.75),
                                  ),
                                ),
                                child: Text(
                                  metadata.codeLabel,
                                  style: CodexTypography.dossierTitle(accent),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          metadata.title,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CodexTypography.screenTitle(
                            p.textPrimary,
                          ).copyWith(fontSize: 20),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          metadata.classificationLabel,
                          textAlign: TextAlign.center,
                          style: CodexTypography.badge(accent),
                        ),
                        const SizedBox(height: 18),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            height: 4,
                            color: accent.withValues(alpha: 0.20),
                            alignment: Alignment.centerLeft,
                            child: AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              widthFactor: progress.clamp(0.10, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      AnomalyClass.cursed.color,
                                      accent,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          canTapToSkip
                              ? '$statusLabel · Tap to enter'
                              : statusLabel,
                          textAlign: TextAlign.center,
                          style: CodexTypography.metadata(p.textMuted),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
