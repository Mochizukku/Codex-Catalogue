import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/markup/codex_markup.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../models/artifact.dart';
import '../../models/lore_entry.dart';
import '../../providers/codex_providers.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_memorandums_list.dart';
import '../../widgets/codex_rich_text.dart';
import 'codex_link_navigator.dart';

class LoreEntryDetailScreen extends ConsumerStatefulWidget {
  const LoreEntryDetailScreen({
    super.key,
    required this.entry,
    this.previewPendingRevision = false,
  });

  final LoreEntry entry;
  final bool previewPendingRevision;

  @override
  ConsumerState<LoreEntryDetailScreen> createState() =>
      _LoreEntryDetailScreenState();
}

class _LoreEntryDetailScreenState extends ConsumerState<LoreEntryDetailScreen> {
  bool _routeSettled = false;
  Animation<double>? _routeAnim;
  Stream<LoreEntry?>? _liveStream;
  final _scrollCtrl = ScrollController();
  late final CodexReadCompletionTracker _completionTracker =
      CodexReadCompletionTracker(
        scrollController: _scrollCtrl,
        onCompleted: _awardReadCompletion,
      );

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
        widget.entry.status != ArtifactStatus.approved) {
      return;
    }
    _completionTracker.start();
  }

  Future<bool> _awardReadCompletion() async {
    final ready = ref.read(firebaseReadyProvider);
    final user = ref.read(currentUserProvider).valueOrNull;
    if (!ready || user == null || widget.previewPendingRevision) return false;
    if (widget.entry.status != ArtifactStatus.approved) return true;
    try {
      final awarded = await ref
          .read(firestoreServiceProvider)
          .awardTruthPointsOnce(
            userId: user.uid,
            claimKey: CodexTruthPoints.loreCompleteClaim(
              widget.entry.division,
              widget.entry.id,
            ),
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
    final user = ref.watch(currentUserProvider).valueOrNull;
    final useLiveStream =
        ref.watch(firebaseReadyProvider) && !widget.entry.isSeedEntry;

    if (_routeSettled && useLiveStream && _liveStream == null) {
      _liveStream = ref
          .read(firestoreServiceProvider)
          .watchLoreEntryById(widget.entry.division, widget.entry.id);
    }

    return Theme(
      data: CodexTheme.build(readerMode),
      child: StreamBuilder<LoreEntry?>(
        stream: _routeSettled && useLiveStream ? _liveStream : null,
        initialData: widget.entry,
        builder: (context, snap) {
          final rawCurrent = snap.data ?? widget.entry;
          final current = widget.previewPendingRevision
              ? rawCurrent.withPendingRevision()
              : rawCurrent;
          final p = context.codex;
          final classColor = current.classificationColor;
          final orderedKeys = current.orderedAttributeKeys;
          final hasCustomBackdrop = current.backdropStyle?.isCustomized ?? false;

          return Scaffold(
            backgroundColor: p.background,
            body: CodexAmbientBackground(
              style: current.backdropStyle,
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
                                    label: '‹ ${current.division.label}',
                                    onTap: () => Navigator.of(context).pop(),
                                  ),
                                  Flexible(
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      alignment: WrapAlignment.end,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        if (user != null)
                                          CodexTruthPointsBadge(
                                            truthPoints: user.truthPoints,
                                          ),
                                        if (current.isOfficialCanon)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: p.pillSurface,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: p.accent,
                                              ),
                                            ),
                                            child: Text(
                                              'Canon',
                                              style: CodexTypography.badge(
                                                p.accent,
                                              ),
                                            ),
                                          ),
                                        if (current.isSeedEntry)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: p.pillSurface,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: p.border,
                                              ),
                                            ),
                                            child: Text(
                                              'Archive Seed',
                                              style: CodexTypography.badge(
                                                p.textMuted,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              CodexSectionCard(
                                padding: const EdgeInsets.all(16),
                                glowColor: classColor,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '${current.division.glyph}  ${current.entryCode}',
                                          style: CodexTypography.dossierTitle(
                                            p.accent,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: classColor.withValues(
                                              alpha: 0.16,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: classColor,
                                            ),
                                          ),
                                          child: Text(
                                            current.classification,
                                            style: CodexTypography.badge(
                                              classColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      current.title,
                                      style: CodexTypography.screenTitle(
                                        p.textPrimary,
                                      ).copyWith(fontSize: 22),
                                    ),
                                    if (!current.isFieldHidden(
                                          LoreEntry.originFieldKey,
                                        ) &&
                                        current.originOrDomain
                                            .trim()
                                            .isNotEmpty) ...[
                                      const SizedBox(height: 10),
                                      _LoreMetaRow(
                                        label: current.resolvedOriginLabel,
                                        value: current.originOrDomain,
                                        fontSize:
                                            CodexTypography.body(
                                              p.textPrimary,
                                            ).fontSize ??
                                            15.0,
                                        onLinkTap: (link) =>
                                            navigateToCodexLog(
                                              context,
                                              ref,
                                              link,
                                            ),
                                      ),
                                    ],
                                    for (final key in orderedKeys) ...[
                                      const SizedBox(height: 6),
                                      _LoreMetaRow(
                                        label: key,
                                        value: current.attributes[key]!,
                                        fontSize:
                                            CodexTypography.body(
                                              p.textPrimary,
                                            ).fontSize ??
                                            15.0,
                                        onLinkTap: (link) =>
                                            navigateToCodexLog(
                                              context,
                                              ref,
                                              link,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              for (final sec in current.loreSectionOrder) ...[
                                if (sec == ArchiveDivision.loreSectionSummary &&
                                    !current.isFieldHidden(
                                      LoreEntry.summarySectionKey,
                                    ) &&
                                    current.summary.trim().isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  RepaintBoundary(
                                    child: CodexSectionCard(
                                      padding: const EdgeInsets.all(14),
                                      borderColor: current.division.accentColor
                                          .withValues(alpha: 0.45),
                                      glowColor: current.division.accentColor,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            current.resolvedSummaryTitle,
                                            style: CodexTypography.artifactId(
                                              p.accent,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          CodexRichText(
                                            content: current.summary,
                                            baseFontSize:
                                                CodexTypography.body(
                                                  p.textPrimary,
                                                ).fontSize ??
                                                15.0,
                                            onLinkTap: (link) =>
                                                navigateToCodexLog(
                                                  context,
                                                  ref,
                                                  link,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                                if (sec ==
                                    ArchiveDivision.loreSectionDossier) ...[
                                  const SizedBox(height: 16),
                                  RepaintBoundary(
                                    child: CodexSectionCard(
                                      padding: const EdgeInsets.all(18),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            current.resolvedDossierTitle,
                                            style: CodexTypography.artifactId(
                                              p.accent,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          if (current.dossierContent
                                              .trim()
                                              .isEmpty)
                                            Text(
                                              'No further dossier records transcribed.',
                                              style: CodexTypography.transcript(
                                                p.textPrimary,
                                                fontSize: fontSize,
                                              ),
                                            )
                                          else
                                            CodexRichText(
                                              content: current.dossierContent,
                                              baseFontSize: fontSize,
                                              onLinkTap: (link) =>
                                                  navigateToCodexLog(
                                                    context,
                                                    ref,
                                                    link,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                              CodexMemorandumsList(
                                memorandums: current.memorandums,
                                accentColor: current.division.accentColor,
                                hidden: current.memorandumsHidden,
                                sectionTitles: current.sectionTitles,
                                baseFontSize:
                                    CodexTypography.body(
                                      p.textPrimary,
                                    ).fontSize ??
                                    15.0,
                                onLinkTap: (link) =>
                                    navigateToCodexLog(context, ref, link),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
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
                            final next = fontSize >= 21 ? 17.0 : 13.0;
                            ref.read(readerFontSizeProvider.notifier).state =
                                next;
                          },
                          onIncreaseFont: () {
                            final next = fontSize <= 13 ? 17.0 : 21.0;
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

class _LoreMetaRow extends StatelessWidget {
  const _LoreMetaRow({
    required this.label,
    required this.value,
    required this.fontSize,
    this.onLinkTap,
  });

  final String label;
  final String value;
  final double fontSize;
  final ValueChanged<CodexLogLink>? onLinkTap;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 144,
          child: Text(label, style: CodexTypography.metadata(p.textMuted)),
        ),
        Expanded(
          child: CodexRichText(
            content: value,
            baseFontSize: fontSize,
            onLinkTap: onLinkTap,
          ),
        ),
      ],
    );
  }
}
