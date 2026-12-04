import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/markup/codex_markup.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../models/artifact.dart';
import '../../providers/codex_providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_memorandums_list.dart';
import '../../widgets/codex_rich_text.dart';
import '../../widgets/codex_tutorial_dialog.dart';
import '../archive/codex_link_navigator.dart';
import '../transcribe/transcribe_screen.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({
    super.key,
    required this.artifact,
    this.backLabel = '‹ Archive',
    this.previewPendingRevision = false,
  });

  final Artifact artifact;
  final String backLabel;
  final bool previewPendingRevision;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  bool _bypassFlagOverlay = false;
  bool _routeSettled = false;
  Animation<double>? _routeAnim;
  Stream<Artifact?>? _liveArtifactStream;
  final _scrollCtrl = ScrollController();
  late final CodexTourController _tour;
  late final CodexReadCompletionTracker _completionTracker =
      CodexReadCompletionTracker(
        scrollController: _scrollCtrl,
        onCompleted: _awardReadCompletion,
      );

  @override
  void initState() {
    super.initState();
    _tour = ref.read(codexTourProvider);
    _scrollCtrl.addListener(_onScrollForTour);
    _tour.onScrollReaderToEnd = _scrollToBottomForTour;
  }

  void _onScrollForTour() {
    if (!_tour.isWaitingFor(CodexTourAction.finishedReading)) return;
    if (!_scrollCtrl.hasClients) return;
    final max = _scrollCtrl.position.maxScrollExtent;
    if (max > 40 && _scrollCtrl.offset >= max - 80) {
      _tour.notifyAction(CodexTourAction.finishedReading);
    }
  }

  void _scrollToBottomForTour() {
    if (!mounted || !_scrollCtrl.hasClients) return;
    final max = _scrollCtrl.position.maxScrollExtent;
    if (max <= 0) return;
    if (CodexRenderModeScope.isPerformanceMode(context)) {
      _scrollCtrl.jumpTo(max);
    } else {
      _scrollCtrl.animateTo(
        max,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final anim = ModalRoute.of(context)?.animation;
    if (anim != _routeAnim) {
      _routeAnim?.removeStatusListener(_onRouteStatus);
      _routeAnim = anim;
      if (anim == null || anim.isCompleted) {
        _routeSettled = true;
        _startCompletionTrackingIfEligible();
      } else {
        anim.addStatusListener(_onRouteStatus);
      }
    }
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_routeSettled && mounted) {
      setState(() => _routeSettled = true);
      _startCompletionTrackingIfEligible();
    }
  }

  void _startCompletionTrackingIfEligible() {
    if (!ref.read(firebaseReadyProvider) ||
        widget.previewPendingRevision ||
        widget.artifact.status != ArtifactStatus.approved) {
      return;
    }
    _completionTracker.start();
  }

  Future<bool> _awardReadCompletion() async {
    final ready = ref.read(firebaseReadyProvider);
    final user = ref.read(currentUserProvider).valueOrNull;
    if (!ready || user == null || widget.previewPendingRevision) return false;
    if (widget.artifact.status != ArtifactStatus.approved) return true;
    try {
      final awarded = await ref
          .read(firestoreServiceProvider)
          .awardTruthPointsOnce(
            userId: user.uid,
            claimKey: CodexTruthPoints.artifactCompleteClaim(widget.artifact.id),
            points: CodexTruthPoints.storyComplete,
          );
      if (awarded > 0 && mounted) {
        showCodexToast(context, '✦ +$awarded Truth Points · Completed reading');
      }
      return true;
    } catch (e) {
      debugPrint('TP completion claim failed: $e');
      return false;
    }
  }

  @override
  void dispose() {
    if (identical(_tour.onScrollReaderToEnd, _scrollToBottomForTour)) {
      _tour.onScrollReaderToEnd = null;
    }
    _scrollCtrl.removeListener(_onScrollForTour);
    _routeAnim?.removeStatusListener(_onRouteStatus);
    _completionTracker.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final globalMode = ref.watch(globalThemeModeProvider);
    final readerMode = ref.watch(readerThemeOverrideProvider) ?? globalMode;
    final sceneEnabled = ref.watch(readerBackdropEnabledProvider);
    final fontSize = ref.watch(readerFontSizeProvider);
    final vaultMap = ref.watch(vaultProvider);
    final user = ref.watch(currentUserProvider).valueOrNull;

    final ready = ref.watch(firebaseReadyProvider);
    if (_routeSettled && ready && _liveArtifactStream == null) {
      _liveArtifactStream = ref
          .read(firestoreServiceProvider)
          .watchArtifactById(widget.artifact.id);
    }

    return Theme(
      data: CodexTheme.build(readerMode),
      child: StreamBuilder<Artifact?>(
        stream: _routeSettled && ready ? _liveArtifactStream : null,
        initialData: widget.artifact,
        builder: (context, snap) {
          final rawArt = snap.data ?? widget.artifact;
          final art =
              widget.previewPendingRevision ? rawArt.withPendingRevision() : rawArt;
          final p = context.codex;
          final vaultEntry = vaultMap[art.id];
          final isBookmarked = vaultEntry?.isBookmarked ?? false;
          final isOffline = vaultEntry?.isOfflineSaved ?? false;
          final showFlagged = art.isFlagged && !_bypassFlagOverlay;
          final canRevise =
              user != null && (user.uid == art.authorId || user.role.isCouncil);

          final hasCustomBackdrop = art.backdropStyle?.isCustomized ?? false;

          return Scaffold(
            backgroundColor: p.background,
            body: CodexAmbientBackground(
              style: art.backdropStyle,
              enabled: sceneEnabled,
              child: SafeArea(
                child: Stack(
                  children: [
                    SingleChildScrollView(
                      controller: _scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 86),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 740),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  CodexIconPillButton(
                                    label: widget.backLabel,
                                    onTap: () => Navigator.of(context).pop(),
                                  ),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (user != null) ...[
                                            CodexTruthPointsBadge(
                                              truthPoints: user.truthPoints,
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          CodexIconPillButton(
                                            label: isBookmarked ? '★' : '☆',
                                            active: isBookmarked,
                                            onTap: () async {
                                              final next = await ref
                                                  .read(vaultProvider.notifier)
                                                  .toggleBookmark(art);
                                              if (user != null &&
                                                  ref.read(
                                                    firebaseReadyProvider,
                                                  )) {
                                                await ref
                                                    .read(
                                                      firestoreServiceProvider,
                                                    )
                                                    .toggleUserBookmark(
                                                      userId: user.uid,
                                                      artifactId: art.id,
                                                      bookmark: next,
                                                    );
                                              }
                                              if (context.mounted) {
                                                showCodexToast(
                                                  context,
                                                  next
                                                      ? 'Bookmarked'
                                                      : 'Removed bookmark',
                                                );
                                              }
                                            },
                                          ),
                                          const SizedBox(width: 6),
                                          CodexIconPillButton(
                                            label: '⇩',
                                            active: isOffline,
                                            onTap: () async {
                                              final next = await ref
                                                  .read(vaultProvider.notifier)
                                                  .toggleOffline(art);
                                              if (context.mounted) {
                                                showCodexToast(
                                                  context,
                                                  next
                                                      ? 'Saved for offline reading'
                                                      : 'Removed offline copy',
                                                );
                                              }
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _DossierHeaderCard(
                                key: _tour.readerStoryBodyKey,
                                artifact: art,
                              ),
                              for (final section in art.sectionOrder)
                                RepaintBoundary(
                                  child: _OrderedSectionBlock(
                                    section: section,
                                    artifact: art,
                                    fontSize: fontSize,
                                    localImagePath: vaultEntry?.localImagePath,
                                    onLinkTap: (link) =>
                                        navigateToCodexLog(context, ref, link),
                                  ),
                                ),
                              RepaintBoundary(
                                child: CodexMemorandumsList(
                                  memorandums: art.memorandums,
                                  accentColor: art.anomalyClassColor,
                                  hidden: art.memorandumsHidden,
                                  sectionTitles: art.sectionTitles,
                                  baseFontSize:
                                      CodexTypography.body(
                                        p.textPrimary,
                                      ).fontSize ??
                                      15.0,
                                  onLinkTap: (link) =>
                                      navigateToCodexLog(context, ref, link),
                                ),
                              ),
                              if (art.status == ArtifactStatus.approved &&
                                  !widget.previewPendingRevision) ...[
                                const SizedBox(height: 16),
                                _VoteBar(
                                  key: _tour.readerVoteBarKey,
                                  artifact: art,
                                  userId: user?.uid,
                                  enableStream: _routeSettled,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 14,
                      child: Center(
                        child: CodexReaderToolbar(
                          activeMode: readerMode,
                          sceneActive: hasCustomBackdrop ? sceneEnabled : null,
                          onToggleScene: hasCustomBackdrop
                              ? () => ref
                                        .read(
                                          readerBackdropEnabledProvider
                                              .notifier,
                                        )
                                        .state =
                                    !sceneEnabled
                              : null,
                          onDecreaseFont: () {
                            final next = fontSize >= 21
                                ? 17.0
                                : (fontSize <= 13 ? 13.0 : 13.0);
                            ref.read(readerFontSizeProvider.notifier).state =
                                next;
                          },
                          onIncreaseFont: () {
                            final next = fontSize <= 13
                                ? 17.0
                                : (fontSize >= 21 ? 21.0 : 21.0);
                            ref.read(readerFontSizeProvider.notifier).state =
                                next;
                          },
                          onSelectMode: (m) =>
                              ref
                                      .read(
                                        readerThemeOverrideProvider.notifier,
                                      )
                                      .state =
                                  m,
                        ),
                      ),
                    ),
                    if (showFlagged)
                      Positioned.fill(
                        child: _FlaggedAnomalyOverlay(
                          rating: art.rating,
                          canRevise: canRevise,
                          onProceed: () =>
                              setState(() => _bypassFlagOverlay = true),
                          onRevise: () {
                            Navigator.of(context).pushReplacement(
                              buildCodexSlideRoute<void>(
                                StudioWizardScreen(initialArtifact: art),
                              ),
                            );
                          },
                          onBack: () => Navigator.of(context).pop(),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DossierHeaderCard extends StatelessWidget {
  const _DossierHeaderCard({super.key, required this.artifact});

  final Artifact artifact;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return CodexSectionCard(
      padding: const EdgeInsets.all(15),
      glowColor: artifact.anomalyClassColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                artifact.bracketedCode,
                style: CodexTypography.dossierTitle(p.textPrimary),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: artifact.anomalyClassColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: artifact.anomalyClassColor),
                  ),
                  child: Text(
                    artifact.anomalyClassDisplay,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CodexTypography.badge(artifact.anomalyClassColor),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _DossierRow(label: 'Origin', value: artifact.historicalOrigin),
          const SizedBox(height: 4),
          _DossierRow(label: 'Catalogued by', value: artifact.clairvoyanceName),
          if (artifact.status != ArtifactStatus.approved) ...[
            const SizedBox(height: 4),
            _DossierRow(
              label: 'Status',
              value: artifact.status.displayLabel,
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderedSectionBlock extends StatelessWidget {
  const _OrderedSectionBlock({
    required this.section,
    required this.artifact,
    required this.fontSize,
    required this.localImagePath,
    required this.onLinkTap,
  });

  final ArtifactSection section;
  final Artifact artifact;
  final double fontSize;
  final String? localImagePath;
  final ValueChanged<CodexLogLink> onLinkTap;

  @override
  Widget build(BuildContext context) {
    if (artifact.isSectionHidden(section)) {
      return const SizedBox.shrink();
    }
    final p = context.codex;
    final bodyFontSize = CodexTypography.body(p.textPrimary).fontSize ?? 15.0;
    return switch (section) {
      ArtifactSection.description =>
        artifact.description.trim().isEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 14),
                child: CodexSectionCard(
                  padding: const EdgeInsets.all(14),
                  glowColor: artifact.anomalyClassColor,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        artifact.readerTitleFor(ArtifactSection.description),
                        style: CodexTypography.artifactId(p.accent),
                      ),
                      const SizedBox(height: 6),
                      CodexRichText(
                        content: artifact.description.trim(),
                        baseFontSize: bodyFontSize,
                        onLinkTap: onLinkTap,
                      ),
                    ],
                  ),
                ),
              ),
      ArtifactSection.illustration => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (artifact
                .readerTitleFor(ArtifactSection.illustration)
                .isNotEmpty) ...[
              Text(
                artifact.readerTitleFor(ArtifactSection.illustration),
                style: CodexTypography.artifactId(p.accent),
              ),
              const SizedBox(height: 8),
            ],
            _RelicVisualFrame(
              artifact: artifact,
              localImagePath: localImagePath,
              onLinkTap: onLinkTap,
            ),
          ],
        ),
      ),
      ArtifactSection.recovery =>
        artifact.adventurerRecoveryNote.trim().isEmpty
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 14),
                child: CodexSectionCard(
                  padding: const EdgeInsets.all(14),
                  glowColor: artifact.anomalyClassColor,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        artifact.readerTitleFor(ArtifactSection.recovery),
                        style: CodexTypography.artifactId(p.accent),
                      ),
                      const SizedBox(height: 6),
                      CodexRichText(
                        content: artifact.adventurerRecoveryNote.trim(),
                        baseFontSize: bodyFontSize,
                        onLinkTap: onLinkTap,
                      ),
                    ],
                  ),
                ),
              ),
      ArtifactSection.chapter => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: CodexRichText(
          content: artifact.chapterContent,
          baseFontSize: fontSize,
          onLinkTap: onLinkTap,
        ),
      ),
    };
  }
}

class _DossierRow extends StatelessWidget {
  const _DossierRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 88,
          child: Text(label, style: CodexTypography.dossierLabel(p.textMuted)),
        ),
        Expanded(
          child: Text(
            value,
            style: CodexTypography.dossierLabel(p.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _RelicVisualFrame extends ConsumerWidget {
  const _RelicVisualFrame({
    required this.artifact,
    this.localImagePath,
    this.onLinkTap,
  });

  final Artifact artifact;
  final String? localImagePath;
  final ValueChanged<CodexLogLink>? onLinkTap;

  void _inspectImage(BuildContext context, Widget image) {
    final p = context.codex;
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: p.accent.withValues(alpha: 0.7)),
        ),
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: image,
              ),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(ctx).pop(),
              icon: Icon(Icons.close, color: p.textPrimary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _wrapImagePresentation(
    BuildContext context,
    WidgetRef ref, {
    required Widget content,
    required Widget inspectContent,
  }) {
    final p = context.codex;
    final frameStyle = CodexIllustrationFrame.resolveFrameStyle(
      p,
      artifact.illustrationFrame,
      artifact.anomalyClassColor,
    );
    final isClassified =
        artifact.illustrationFrame == ArtifactImageFrameStyle.classified;
    final viewerLevel =
        ref.watch(currentUserProvider).valueOrNull?.hierarchyLevel ?? 0;

    final framed = CodexIllustrationFrame(
      maxHeight: artifact.illustrationSize.maxHeight,
      borderColor: frameStyle.borderColor,
      showBorder: frameStyle.showBorder,
      fitCover: artifact.illustrationFit == ArtifactImageFit.cover,
      onTap: isClassified ? null : () => _inspectImage(context, inspectContent),
      child: content,
    );

    final visual = isClassified
        ? CodexClassifiedImageVeil(
            viewerLevel: viewerLevel,
            onRevealedInspect: () => _inspectImage(context, inspectContent),
            child: framed,
          )
        : framed;

    final caption = artifact.customIllustrationCaption;
    if (caption == null) return visual;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        visual,
        const SizedBox(height: 8),
        CodexRichText(
          content: caption,
          baseFontSize:
              (CodexTypography.metadata(p.textMuted).fontSize ?? 13.0) + 1.0,
          onLinkTap: onLinkTap,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.codex;
    final boxFit = artifact.illustrationFit == ArtifactImageFit.cover
        ? BoxFit.cover
        : BoxFit.contain;

    if (localImagePath != null && File(localImagePath!).existsSync()) {
      final file = File(localImagePath!);
      return _wrapImagePresentation(
        context,
        ref,
        inspectContent: Image.file(file, fit: BoxFit.contain),
        content: Image.file(
          file,
          fit: boxFit,
          errorBuilder: (_, _, _) => CorruptedVisionFallback(
            caption: artifact.customRedactedCaption,
          ),
        ),
      );
    }

    final url = artifact.primaryImageUrl;
    if (url == null) {
      final staged = artifact.stagedImageBase64;
      if (staged != null && staged.isNotEmpty) {
        try {
          final bytes = base64Decode(staged);
          return _wrapImagePresentation(
            context,
            ref,
            inspectContent: Image.memory(bytes, fit: BoxFit.contain),
            content: Image.memory(
              bytes,
              fit: boxFit,
              errorBuilder: (_, _, _) => CorruptedVisionFallback(
                caption: artifact.customRedactedCaption,
              ),
            ),
          );
        } catch (_) {
          return CorruptedVisionFallback(
            caption: artifact.customRedactedCaption,
          );
        }
      }
      return CorruptedVisionFallback(
        caption: artifact.customRedactedCaption,
      );
    }

    return _wrapImagePresentation(
      context,
      ref,
      inspectContent: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain),
      content: CachedNetworkImage(
        imageUrl: url,
        fit: boxFit,
        placeholder: (_, _) => Container(
          height: 180,
          color: p.surface,
          alignment: Alignment.center,
          child: CircularProgressIndicator(color: p.accent),
        ),
        errorWidget: (_, _, _) => CorruptedVisionFallback(
          caption: artifact.customRedactedCaption,
        ),
      ),
    );
  }
}

class _VoteBar extends ConsumerWidget {
  const _VoteBar({
    super.key,
    required this.artifact,
    this.userId,
    this.enableStream = true,
  });

  final Artifact artifact;
  final String? userId;
  final bool enableStream;

  Future<void> _submitVote(
    BuildContext context,
    WidgetRef ref,
    bool ready,
    int voteValue,
  ) async {
    if (userId == null || !ready) return;
    try {
      final awarded = await ref
          .read(firestoreServiceProvider)
          .castVote(
            artifactId: artifact.id,
            userId: userId!,
            voteValue: voteValue,
          );
      if (awarded > 0 && context.mounted) {
        showCodexToast(context, '✦ +$awarded Truth Points · Vote recorded');
      }
    } catch (e) {
      if (context.mounted) {
        showCodexToast(context, AuthService.formatAuthError(e));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.codex;
    final ready = ref.watch(firebaseReadyProvider);
    final voteStream = enableStream && ready && userId != null
        ? ref
              .watch(firestoreServiceProvider)
              .watchUserVote(artifact.id, userId!)
        : null;

    return StreamBuilder<int>(
      stream: voteStream,
      initialData: 0,
      builder: (context, snap) {
        final myVote = snap.data ?? 0;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(
                  'Rate this chapter',
                  style: CodexTypography.metadata(p.textMuted),
                ),
                const SizedBox(width: 8),
                CodexIconPillButton(
                  label: '▲',
                  active: myVote == 1,
                  onTap: () {
                    _submitVote(context, ref, ready, 1);
                    ref
                        .read(codexTourProvider)
                        .notifyAction(CodexTourAction.votedStory);
                  },
                ),
                const SizedBox(width: 6),
                CodexIconPillButton(
                  label: '▼',
                  active: myVote == -1,
                  onTap: () {
                    _submitVote(context, ref, ready, -1);
                    ref
                        .read(codexTourProvider)
                        .notifyAction(CodexTourAction.votedStory);
                  },
                ),
              ],
            ),
            CodexVoteCountsPillRow(
              upvotes: artifact.upvotes,
              downvotes: artifact.downvotes,
            ),
          ],
        );
      },
    );
  }
}

class _FlaggedAnomalyOverlay extends StatelessWidget {
  const _FlaggedAnomalyOverlay({
    required this.rating,
    required this.canRevise,
    required this.onProceed,
    required this.onRevise,
    required this.onBack,
  });

  final int rating;
  final bool canRevise;
  final VoidCallback onProceed;
  final VoidCallback onRevise;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final signed = rating >= 0 ? '+$rating' : '−${rating.abs()}';
    return Stack(
      fit: StackFit.expand,
      children: [
        BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
          child: Container(color: p.background.withValues(alpha: 0.80)),
        ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.danger),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('⚠', style: TextStyle(fontSize: 26, color: p.accent)),
                  const SizedBox(height: 6),
                  Text(
                    'Flagged anomaly',
                    style: CodexTypography.warningHeading(p.danger),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Readers rated this chapter $signed, below the visibility threshold.',
                    textAlign: TextAlign.center,
                    style: CodexTypography.body(p.textMuted),
                  ),
                  const SizedBox(height: 12),
                  CodexButton(label: 'Proceed anyway', onTap: onProceed),
                  if (canRevise) ...[
                    const SizedBox(height: 8),
                    CodexButton(
                      label: 'Revise transcription',
                      filled: false,
                      onTap: onRevise,
                    ),
                  ],
                  const SizedBox(height: 8),
                  CodexButton(
                    label: 'Back to archive',
                    filled: false,
                    mutedOutline: true,
                    onTap: onBack,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
