import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/markup/codex_markup_controller.dart';
import '../../core/media/codex_image_processor.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../models/artifact.dart';
import '../../models/codex_backdrop_style.dart';
import '../../models/lore_entry.dart';
import '../../providers/codex_providers.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_reading_portal.dart';
import '../../widgets/codex_rich_text.dart';
import '../../widgets/codex_tutorial_dialog.dart';
import '../auth/auth_screen.dart';
import 'widgets/backdrop_customizer_section.dart';
import 'widgets/chapter_composer.dart';
import 'widgets/fullscreen_editor_screen.dart';
import 'widgets/memorandum_editor_section.dart';
import 'widgets/relic_crop_dialog.dart';

class TranscribeScreen extends ConsumerStatefulWidget {
  const TranscribeScreen({super.key});

  @override
  ConsumerState<TranscribeScreen> createState() => _TranscribeScreenState();
}

class _TranscribeScreenState extends ConsumerState<TranscribeScreen> {
  ArtifactStatus? _statusFilter;
  late final CodexTourController _tour;

  void _openStudioForTour() {
    if (mounted) _openStudio();
  }

  @override
  void initState() {
    super.initState();
    _tour = ref.read(codexTourProvider);
    _tour.onOpenTranscribeStudio = _openStudioForTour;
  }

  @override
  void dispose() {
    if (_tour.onOpenTranscribeStudio == _openStudioForTour) {
      _tour.onOpenTranscribeStudio = null;
    }
    super.dispose();
  }

  Future<void> _deleteDraft({Artifact? artifact, LoreEntry? loreEntry}) async {
    if (!ref.read(firebaseReadyProvider)) return;
    try {
      final fs = ref.read(firestoreServiceProvider);
      if (artifact != null) {
        await fs.deleteArtifact(artifact.id);
      } else if (loreEntry != null) {
        await fs.deleteLoreEntry(loreEntry.division, loreEntry.id);
      }
      if (mounted) {
        showCodexToast(context, 'Draft deleted');
      }
    } catch (e) {
      if (mounted) {
        showCodexToast(context, 'Failed to delete draft: $e');
      }
    }
  }

  void _openStudio({Artifact? artifact, LoreEntry? loreEntry}) {
    ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
    final draftFuture = (artifact == null && loreEntry == null)
        ? ref.read(vaultLocalServiceProvider).loadLocalDraft()
        : null;
    Navigator.of(context).push(
      buildCodexReadingRoute(
        metadata: CodexReadingPortalMetadata.studio(
          artifact: artifact,
          loreEntry: loreEntry,
        ),
        onPreload: draftFuture != null ? () => draftFuture : null,
        builder: (_) => StudioWizardScreen(
          initialArtifact: artifact,
          initialLoreEntry: loreEntry,
          preloadedDraftFuture: draftFuture,
        ),
      ),
    );
    ref.read(codexTourProvider).notifyAction(CodexTourAction.openedStudio);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final user = ref.watch(currentUserProvider).valueOrNull;
    final submissionsAsync = ref.watch(authorSubmissionsProvider);
    final realmSubs =
        ref.watch(authorLoreSubmissionsProvider(ArchiveDivision.realms)).valueOrNull ??
        const <LoreEntry>[];
    final goiSubs =
        ref
            .watch(
              authorLoreSubmissionsProvider(ArchiveDivision.groupsOfInterest),
            )
            .valueOrNull ??
        const <LoreEntry>[];
    final entitySubs =
        ref.watch(authorLoreSubmissionsProvider(ArchiveDivision.entities)).valueOrNull ??
        const <LoreEntry>[];
    final allLoreSubs = [...realmSubs, ...goiSubs, ...entitySubs];

    if (user == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'CLAIRVOYANCE STUDIO',
              style: CodexTypography.screenTitle(p.textPrimary)
                  .copyWith(letterSpacing: 1.5),
            ),
            Text(
              'Transcribe recovered artifact memories',
              style: CodexTypography.metadata(p.textMuted),
            ),
            const Spacer(),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: CodexSectionCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_note, size: 36, color: p.accent),
                      const SizedBox(height: 10),
                      Text(
                        'Only initiated Level 2+ Seekers, The Seer, and The Sage may transcribe artifact memories.',
                        textAlign: TextAlign.center,
                        style: CodexTypography.body(p.textMuted),
                      ),
                      const SizedBox(height: 16),
                      CodexButton(
                        label: 'Sign Up / Sign In to Transcribe',
                        onTap: () => Navigator.of(context).push(
                          buildCodexSlideRoute(
                            const AuthScreen(initialSignUp: true),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Spacer(),
          ],
        ),
      );
    }

    if (!user.canCreateLogs) {
      final progress =
          (user.truthPoints / CodexTruthPoints.level2Threshold).clamp(0.0, 1.0);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'CLAIRVOYANCE STUDIO',
              style: CodexTypography.screenTitle(p.textPrimary)
                  .copyWith(letterSpacing: 1.5),
            ),
            Text(
              '${user.rankTitle} · Level ${user.hierarchyLevel}',
              style: CodexTypography.metadata(p.textMuted),
            ),
            const Spacer(),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: CodexSectionCard(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(Icons.lock_outline, size: 34, color: p.accent),
                      const SizedBox(height: 10),
                      Text(
                        'INITIATION REQUIRED · LEVEL 2',
                        textAlign: TextAlign.center,
                        style: CodexTypography.artifactId(p.accent),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Only Level 2 Seekers (${CodexTruthPoints.level2Threshold}+ Truth Points) may transcribe new logs. Explore the Archive first to prove your insight.',
                        textAlign: TextAlign.center,
                        style: CodexTypography.body(p.textPrimary),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 7,
                          backgroundColor: p.pillSurface,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '✦ ${user.truthPoints} / ${CodexTruthPoints.level2Threshold} Truth Points (${user.truthPointsToLevel2} TP to Level 2)',
                        textAlign: TextAlign.center,
                        style: CodexTypography.metadata(p.textMuted),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'How to earn Truth Points:\n'
                        '• Open a new log: +${CodexTruthPoints.storyOpen} TP\n'
                        '• Read a log until the end: +${CodexTruthPoints.storyComplete} TP\n'
                        '• Vote on an artifact: +${CodexTruthPoints.voteArtifact} TP\n'
                        '• Create a new log (Level 2+): +${CodexTruthPoints.logCreate} TP',
                        style: CodexTypography.metadata(p.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Spacer(),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CLAIRVOYANCE STUDIO',
                      style: CodexTypography.screenTitle(p.textPrimary)
                          .copyWith(letterSpacing: 1.5),
                    ),
                    Text(
                      'Your memory transcriptions & drafts',
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ],
                ),
              ),
              CodexIconPillButton(
                label: '? Guide',
                onTap: () => ref
                    .read(codexTourProvider)
                    .startAuthorTour(startInsideTranscribe: true),
              ),
              const SizedBox(width: 8),
              CodexIconPillButton(
                key: ref.read(codexTourProvider).transcribeNewButtonKey,
                label: '＋ New',
                active: true,
                onTap: () => _openStudio(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            key: ref.read(codexTourProvider).transcribeFilterRowKey,
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                CodexChip(
                  label: 'All',
                  selected: _statusFilter == null,
                  onTap: () => setState(() => _statusFilter = null),
                ),
                const SizedBox(width: 6),
                for (final s in ArtifactStatus.values) ...[
                  CodexChip(
                    label: s.displayLabel,
                    selected: _statusFilter == s,
                    onTap: () => setState(
                      () => _statusFilter = _statusFilter == s ? null : s,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: switch (submissionsAsync) {
              AsyncData(:final value) => Builder(
                builder: (context) {
                  final filtered = _statusFilter == null
                      ? value
                      : value
                            .where((a) => a.status == _statusFilter)
                            .toList();
                  final filteredLore = _statusFilter == null
                      ? allLoreSubs
                      : allLoreSubs
                            .where((e) => e.status == _statusFilter)
                            .toList();
                  if (filtered.isEmpty && filteredLore.isEmpty) {
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: CodexSectionCard(
                          padding: const EdgeInsets.all(22),
                          child: Text(
                            value.isEmpty && allLoreSubs.isEmpty
                                ? 'No transcriptions submitted yet. Tap ＋ New to open the Clairvoyance Studio.'
                                : 'No transcriptions match this status filter.',
                            textAlign: TextAlign.center,
                            style: CodexTypography.body(p.textMuted),
                          ),
                        ),
                      ),
                    );
                  }

                  final combinedCount = filtered.length + filteredLore.length;
                  return ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: combinedCount,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (ctx, i) {
                      if (i >= filtered.length) {
                        final lore = filteredLore[i - filtered.length];
                        final statusText = lore.hasPendingRevision
                            ? '${lore.status.displayLabel} · Revision pending'
                            : lore.status.displayLabel;
                        final codePrefix = lore.status == ArtifactStatus.approved
                            ? '[${lore.entryCode}] · '
                            : '';
                        return CodexSectionCard(
                          padding: const EdgeInsets.all(13),
                          glowColor: lore.classificationColor,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    lore.division.glyph,
                                    style: CodexTypography.chip(
                                      lore.division.accentColor,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      lore.title.trim().isEmpty
                                          ? 'Untitled Draft'
                                          : lore.title,
                                      style: CodexTypography.cardTitle(
                                        p.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: p.pillSurface,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      statusText,
                                      style: CodexTypography.badge(
                                        lore.status == ArtifactStatus.approved &&
                                                !lore.hasPendingRevision
                                            ? AnomalyClass.beneficial.color
                                            : p.accent,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                [
                                  '$codePrefix${lore.division.label}',
                                  if (lore.classification.trim().isNotEmpty)
                                    lore.classification.trim(),
                                  if (lore.originOrDomain.trim().isNotEmpty)
                                    lore.originOrDomain.trim(),
                                ].join(' · '),
                                style: CodexTypography.metadata(p.textMuted),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (lore.status == ArtifactStatus.draft) ...[
                                    CodexIconPillButton(
                                      label: 'Delete',
                                      onTap: () => _deleteDraft(loreEntry: lore),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  CodexIconPillButton(
                                    label: 'Edit',
                                    onTap: () => _openStudio(loreEntry: lore),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }
                      final item = filtered[i];
                      final statusText = item.hasPendingRevision
                          ? '${item.status.displayLabel} · Revision pending'
                          : item.status.displayLabel;
                      final codePrefix = item.status == ArtifactStatus.approved
                          ? '[${item.numberCode}] · '
                          : '';
                      return CodexSectionCard(
                        padding: const EdgeInsets.all(13),
                        glowColor: item.anomalyClassColor,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: item.anomalyClassColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item.title.trim().isEmpty
                                        ? 'Untitled Draft'
                                        : item.title,
                                    style: CodexTypography.cardTitle(
                                      p.textPrimary,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.pillSurface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    statusText,
                                    style: CodexTypography.badge(
                                      item.status == ArtifactStatus.approved &&
                                              !item.hasPendingRevision
                                          ? AnomalyClass.beneficial.color
                                          : p.accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              [
                                '$codePrefix${item.anomalyClassDisplay}',
                                if (item.historicalOrigin.trim().isNotEmpty)
                                  item.historicalOrigin.trim(),
                              ].join(' · '),
                              style: CodexTypography.metadata(p.textMuted),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (item.status == ArtifactStatus.draft) ...[
                                  CodexIconPillButton(
                                    label: 'Delete',
                                    onTap: () => _deleteDraft(artifact: item),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                CodexIconPillButton(
                                  label: 'Edit',
                                  onTap: () => _openStudio(artifact: item),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
              AsyncError(:final error) => Center(
                child: Text(
                  'Error loading submissions: $error',
                  style: CodexTypography.body(p.danger),
                ),
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
        ],
      ),
    );
  }
}

class StudioWizardScreen extends ConsumerStatefulWidget {
  const StudioWizardScreen({
    super.key,
    this.initialArtifact,
    this.initialLoreEntry,
    this.initialDivision,
    this.preloadedDraftFuture,
  });

  final Artifact? initialArtifact;
  final LoreEntry? initialLoreEntry;
  final ArchiveDivision? initialDivision;
  final Future<Map<String, dynamic>?>? preloadedDraftFuture;

  @override
  ConsumerState<StudioWizardScreen> createState() => _StudioWizardScreenState();
}

class _StudioWizardScreenState extends ConsumerState<StudioWizardScreen> {
  late ArchiveDivision _division;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _anomalyClassCtrl;
  late final CodexMarkupEditingController _eraCtrl;
  late final CodexMarkupEditingController _descriptionCtrl;
  late final CodexMarkupEditingController _recoveryCtrl;
  late final CodexMarkupEditingController _chapterCtrl;
  late final TextEditingController _redactedIllustrationCtrl;
  late final CodexMarkupEditingController _illustrationCaptionCtrl;
  late final TextEditingController _loreClassificationCtrl;
  late List<_LoreAttributeField> _loreAttributes;
  late List<CodexMarkupEditingController> _memorandumCtrls;
  AnomalyClass? _anomalyClass;
  String? _stagedBase64;
  Uint8List? _rawIllustrationBytes;
  ArtifactImageFit _illustrationFit = ArtifactImageFit.contain;
  ArtifactImageSize _illustrationSize = ArtifactImageSize.standard;
  ArtifactImageFrameStyle _illustrationFrame = ArtifactImageFrameStyle.gold;
  late List<ArtifactSection> _sectionOrder;
  Map<String, String> _sectionTitles = {};
  Set<ArtifactSection> _hiddenSections = {};
  Set<String> _loreHiddenFields = {};
  late List<String> _loreSectionOrder;
  bool _loreOriginPreview = false;
  bool _loreSummaryPreview = false;
  bool _memorandumsHidden = false;
  final Set<ArtifactSection> _previewSections = {};
  late CodexBackdropStyle _backdropStyle;
  String? _validationError;
  bool _submitting = false;
  bool _savingDraft = false;
  String? _draftDocId;
  bool _draftLoadScheduled = false;
  Animation<double>? _routeAnim;
  List<String>? _lastEraBase;
  List<Artifact>? _lastEraArts;
  List<String> _cachedEraSuggestions = const [];
  List<String>? _lastClassBase;
  List<Artifact>? _lastClassArts;
  List<String> _cachedClassSuggestions = const [];
  ArchiveDivision? _lastLoreSugDivision;
  List<LoreEntry>? _lastLoreSugEntries;
  List<String> _cachedLoreClassSuggestions = const [];

  bool get _isEditingExisting =>
      widget.initialArtifact != null || widget.initialLoreEntry != null;

  bool get _isPublishedRevision =>
      (widget.initialArtifact?.status == ArtifactStatus.approved) ||
      (widget.initialLoreEntry?.status == ArtifactStatus.approved);

  @override
  void initState() {
    super.initState();
    final initArt = widget.initialArtifact?.withPendingRevision();
    final initLore = widget.initialLoreEntry?.withPendingRevision();
    _division =
        initLore?.division ??
        (initArt != null
            ? ArchiveDivision.artifacts
            : (widget.initialDivision ?? ArchiveDivision.artifacts));
    _titleCtrl = TextEditingController(
      text: initLore?.title ?? initArt?.title ?? '',
    );
    _anomalyClassCtrl = TextEditingController(
      text: initArt?.anomalyClassDisplay ?? '',
    )..addListener(_onAnomalyClassTextChanged);
    _eraCtrl = CodexMarkupEditingController(
      text: initLore?.originOrDomain ?? initArt?.historicalOrigin ?? '',
    );
    _loreClassificationCtrl = TextEditingController(
      text: initLore?.classification ?? '',
    );
    _descriptionCtrl = CodexMarkupEditingController(
      text: initLore?.summary ?? initArt?.description ?? '',
    );
    _recoveryCtrl = CodexMarkupEditingController(
      text: initArt?.adventurerRecoveryNote ?? '',
    );
    _chapterCtrl = CodexMarkupEditingController(
      text: initLore?.dossierContent ?? initArt?.chapterContent ?? '',
    );
    _redactedIllustrationCtrl = TextEditingController(
      text: initArt?.customRedactedCaption ?? '',
    );
    _illustrationCaptionCtrl = CodexMarkupEditingController(
      text: initArt?.customIllustrationCaption ?? '',
    );
    _anomalyClass = initArt?.matchedBaseAnomalyClass;
    _stagedBase64 = initArt?.stagedImageBase64;
    _illustrationFit = initArt?.illustrationFit ?? ArtifactImageFit.contain;
    _illustrationSize = initArt?.illustrationSize ?? ArtifactImageSize.standard;
    _illustrationFrame =
        initArt?.illustrationFrame ?? ArtifactImageFrameStyle.gold;
    _sectionOrder = List.of(
      initArt?.sectionOrder ?? kDefaultArtifactSectionOrder,
    );
    _sectionTitles = Map.of(
      initLore?.sectionTitles ?? initArt?.sectionTitles ?? const {},
    );
    _hiddenSections = Set.of(initArt?.hiddenSections ?? const {});
    _loreHiddenFields = Set.of(initLore?.hiddenFields ?? const {});
    _loreSectionOrder = List.of(
      initLore?.loreSectionOrder ?? ArchiveDivision.defaultLoreSectionOrder,
    );
    _memorandumsHidden =
        initLore?.memorandumsHidden ?? initArt?.memorandumsHidden ?? false;
    _backdropStyle =
        initLore?.backdropStyle ??
        initArt?.backdropStyle ??
        const CodexBackdropStyle();
    _loreAttributes = _buildLoreAttributeFields(
      _division,
      initLore?.attributes ?? const {},
      order: initLore?.attributeOrder ?? const [],
      hidden: _loreHiddenFields,
    );
    final seedMemos =
        initLore?.memorandums ?? initArt?.memorandums ?? const <String>[];
    _memorandumCtrls = [
      for (final memo in seedMemos) CodexMarkupEditingController(text: memo),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.initialArtifact != null ||
        widget.initialLoreEntry != null ||
        _draftLoadScheduled) {
      return;
    }
    if (widget.preloadedDraftFuture != null) {
      _draftLoadScheduled = true;
      _restoreLocalDraft();
      return;
    }
    final anim = ModalRoute.of(context)?.animation;
    if (anim != _routeAnim) {
      _routeAnim?.removeStatusListener(_onRouteStatus);
      _routeAnim = anim;
      if (anim == null || anim.isCompleted) {
        _draftLoadScheduled = true;
        _restoreLocalDraft();
      } else {
        anim.addStatusListener(_onRouteStatus);
      }
    }
  }

  void _onRouteStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        !_draftLoadScheduled &&
        mounted) {
      _draftLoadScheduled = true;
      _restoreLocalDraft();
    }
  }

  void _addMemorandum() {
    setState(() => _memorandumCtrls.add(CodexMarkupEditingController()));
  }

  void _removeMemorandum(int index) {
    if (index < 0 || index >= _memorandumCtrls.length) return;
    final removed = _memorandumCtrls.removeAt(index);
    removed.dispose();
    final updatedTitles = <String, String>{};
    _sectionTitles.forEach((k, v) {
      if (k.startsWith('memorandum_')) {
        final parsed = int.tryParse(k.substring('memorandum_'.length));
        if (parsed != null) {
          if (parsed == index) return;
          final targetIdx = parsed > index ? parsed - 1 : parsed;
          updatedTitles['memorandum_$targetIdx'] = v;
          return;
        }
      }
      updatedTitles[k] = v;
    });
    setState(() => _sectionTitles = updatedTitles);
  }

  List<String> _collectedMemorandums() => _memorandumCtrls
      .map((c) => c.text.trim())
      .where((text) => text.isNotEmpty)
      .toList();

  List<_LoreAttributeField> _buildLoreAttributeFields(
    ArchiveDivision division,
    Map<String, String> seed, {
    List<String> order = const [],
    Set<String> hidden = const {},
  }) {
    final orderedKeys = <String>[];
    if (order.isNotEmpty) {
      for (final k in order) {
        if (!orderedKeys.contains(k)) orderedKeys.add(k);
      }
    } else if (seed.isEmpty) {
      orderedKeys.addAll(division.attributeKeys);
    } else {
      for (final k in division.attributeKeys) {
        orderedKeys.add(k);
      }
      for (final k in seed.keys) {
        if (!orderedKeys.contains(k)) orderedKeys.add(k);
      }
    }
    return [
      for (final key in orderedKeys)
        _LoreAttributeField(
          label: key,
          value: seed[key] ?? '',
          hidden: hidden.contains(key),
        ),
    ];
  }

  void _selectDivision(ArchiveDivision next) {
    if (_division == next) return;
    for (final f in _loreAttributes) {
      f.dispose();
    }
    setState(() {
      _division = next;
      _loreClassificationCtrl.clear();
      _validationError = null;
      _loreHiddenFields.clear();
      _loreSectionOrder = List.of(ArchiveDivision.defaultLoreSectionOrder);
      _loreAttributes = _buildLoreAttributeFields(next, const {});
    });
  }

  Future<void> _restoreLocalDraft() async {
    final draft =
        await (widget.preloadedDraftFuture ??
            ref.read(vaultLocalServiceProvider).loadLocalDraft());
    if (draft == null || !mounted) return;
    setState(() {
      final rawDivision = draft['division'] as String?;
      final hiddenSet = LoreEntry.parseStringSet(draft['hiddenFields']);
      _loreHiddenFields = Set.of(hiddenSet);
      final rawLoreOrder = draft['loreSectionOrder'];
      if (rawLoreOrder is List) {
        _loreSectionOrder = List.of(
          ArchiveDivision.normalizeLoreSectionOrder(rawLoreOrder),
        );
      }
      if (rawDivision != null) {
        final matched = ArchiveDivision.values
            .where((d) => d.name == rawDivision)
            .firstOrNull;
        if (matched != null) {
          for (final f in _loreAttributes) {
            f.dispose();
          }
          _division = matched;
          final rawAttrs = draft['attributes'];
          final seedAttrs = rawAttrs is Map
              ? rawAttrs.map((k, v) => MapEntry(k.toString(), v.toString()))
              : const <String, String>{};
          _loreAttributes = _buildLoreAttributeFields(
            matched,
            seedAttrs,
            order: LoreEntry.parseStringList(draft['attributeOrder']),
            hidden: hiddenSet,
          );
        }
      }
      _titleCtrl.text = (draft['title'] as String?) ?? '';
      _eraCtrl.text = (draft['era'] as String?) ?? '';
      _descriptionCtrl.text = (draft['description'] as String?) ?? '';
      _recoveryCtrl.text = (draft['recovery'] as String?) ?? '';
      _chapterCtrl.text = (draft['chapter'] as String?) ?? '';
      final draftClass = (draft['anomalyClass'] as String?)?.trim() ?? '';
      _anomalyClassCtrl.text = draftClass;
      _anomalyClass = draftClass.isEmpty
          ? null
          : AnomalyClass.tryFromString(draftClass);
      final rawClass = draft['loreClassification'] as String?;
      if (rawClass != null && rawClass.trim().isNotEmpty) {
        _loreClassificationCtrl.text = rawClass.trim();
      }
      _stagedBase64 = draft['stagedBase64'] as String?;
      final rawOrder = draft['sectionOrder'];
      if (rawOrder is List) {
        _sectionOrder = List.of(ArtifactSection.normalizeOrder(rawOrder));
      }
      _sectionTitles = Map.of(
        Artifact.parseSectionTitles(draft['sectionTitles']),
      );
      _hiddenSections = Set.of(
        Artifact.parseHiddenSections(draft['hiddenSections']),
      );
      _memorandumsHidden = (draft['memorandumsHidden'] as bool?) ?? false;
      _redactedIllustrationCtrl.text =
          (draft['redactedIllustrationText'] as String?) ?? '';
      _illustrationCaptionCtrl.text =
          (draft['illustrationCaption'] as String?) ?? '';
      _illustrationFit = ArtifactImageFit.fromKey(
        draft['illustrationFit'] as String?,
      );
      _illustrationSize = ArtifactImageSize.fromKey(
        draft['illustrationSize'] as String?,
      );
      _illustrationFrame = ArtifactImageFrameStyle.fromKey(
        draft['illustrationFrame'] as String?,
      );
      final draftBackdrop = CodexBackdropStyle.tryFromMap(
        draft['backdropStyle'],
      );
      if (draftBackdrop != null) {
        _backdropStyle = draftBackdrop;
      }
      final rawMemos = Artifact.parseMemorandums(draft['memorandums']);
      if (rawMemos.isNotEmpty) {
        for (final c in _memorandumCtrls) {
          c.dispose();
        }
        _memorandumCtrls = [
          for (final m in rawMemos) CodexMarkupEditingController(text: m),
        ];
      }
    });
  }

  void _onAnomalyClassTextChanged() {
    final trimmed = _anomalyClassCtrl.text.trim();
    final resolved = trimmed.isEmpty
        ? null
        : AnomalyClass.tryFromString(trimmed);
    if (resolved != _anomalyClass) {
      setState(() => _anomalyClass = resolved);
    }
  }

  @override
  void dispose() {
    _routeAnim?.removeStatusListener(_onRouteStatus);
    _anomalyClassCtrl.removeListener(_onAnomalyClassTextChanged);
    _titleCtrl.dispose();
    _anomalyClassCtrl.dispose();
    _loreClassificationCtrl.dispose();
    _eraCtrl.dispose();
    _descriptionCtrl.dispose();
    _recoveryCtrl.dispose();
    _chapterCtrl.dispose();
    _redactedIllustrationCtrl.dispose();
    _illustrationCaptionCtrl.dispose();
    for (final f in _loreAttributes) {
      f.dispose();
    }
    for (final c in _memorandumCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  bool _validateForm() {
    String? error;
    if (_division == ArchiveDivision.artifacts) {
      if (_titleCtrl.text.trim().isEmpty) {
        error = 'Enter an artifact title.';
      } else if (_anomalyClassCtrl.text.trim().isEmpty &&
          _anomalyClass == null) {
        error = 'Select or enter an anomaly class.';
      } else if (_eraCtrl.text.trim().isEmpty) {
        error = 'Enter an era, time, or place of origin.';
      } else if (!_hiddenSections.contains(ArtifactSection.description) &&
          _descriptionCtrl.text.trim().isEmpty) {
        error = 'Enter a short description of what is recorded in the logs.';
      } else if (!_hiddenSections.contains(ArtifactSection.recovery) &&
          _recoveryCtrl.text.trim().isEmpty) {
        error = 'Enter the Adventurer recovery log.';
      } else if (_chapterCtrl.text.trim().isEmpty) {
        error = 'Write the Discoverer POV chapter.';
      }
    } else {
      final originLabel = _resolvedLoreTitle(
        LoreEntry.originFieldKey,
        _division.originFieldLabel,
      );
      if (_titleCtrl.text.trim().isEmpty) {
        error = 'Enter a ${_division.label.toLowerCase()} title.';
      } else if (_loreClassificationCtrl.text.trim().isEmpty) {
        error = 'Select or enter a classification.';
      } else if (!_loreHiddenFields.contains(LoreEntry.originFieldKey) &&
          _eraCtrl.text.trim().isEmpty) {
        error = 'Enter ${originLabel.toLowerCase()}.';
      } else if (!_loreHiddenFields.contains(LoreEntry.summarySectionKey) &&
          _descriptionCtrl.text.trim().isEmpty) {
        error = 'Enter a short summary.';
      } else if (_chapterCtrl.text.trim().isEmpty) {
        error = 'Write the full dossier entry.';
      }
    }
    setState(() => _validationError = error);
    return error == null;
  }

  Future<void> _pickIllustration() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    final rawBytes = await picked.readAsBytes();
    if (!mounted) return;
    final prepared = await showRelicCropDialog(context, rawBytes: rawBytes);
    if (prepared == null || !mounted) return;
    setState(() {
      _rawIllustrationBytes = rawBytes;
      _stagedBase64 = base64Encode(prepared.bytes);
      _validationError = null;
    });
  }

  Future<void> _cropCurrentIllustration() async {
    final staged = _stagedBase64;
    Uint8List? src = _rawIllustrationBytes;
    if (src == null && staged != null && staged.isNotEmpty) {
      try {
        src = base64Decode(staged);
      } catch (_) {
        src = null;
      }
    }
    if (src == null) return;
    final prepared = await showRelicCropDialog(context, rawBytes: src);
    if (prepared == null || !mounted) return;
    setState(() => _stagedBase64 = base64Encode(prepared.bytes));
  }

  Artifact _buildArtifactPayload(
    AppUser user, {
    required ArtifactStatus status,
  }) {
    final baseArt = widget.initialArtifact;
    final rawClass = _anomalyClassCtrl.text.trim();
    final resolvedClass = rawClass.isNotEmpty
        ? AnomalyClass.fromString(rawClass)
        : (_anomalyClass ?? AnomalyClass.cursed);
    return Artifact(
      id: _draftDocId ?? baseArt?.id ?? '',
      artifactNumber: baseArt?.artifactNumber,
      title: _titleCtrl.text.trim(),
      description: _descriptionCtrl.text.trim(),
      anomalyClass: resolvedClass,
      anomalyClassLabel: rawClass.isEmpty ? null : rawClass,
      historicalOrigin: _eraCtrl.text.trim(),
      discovererPerspective: 'First-hand Discoverer Account',
      adventurerRecoveryNote: _recoveryCtrl.text.trim(),
      clairvoyanceName: baseArt?.clairvoyanceName ?? user.displayName,
      chapterContent: _chapterCtrl.text,
      imageUrls: baseArt?.imageUrls ?? const [],
      stagedImageBase64: _stagedBase64,
      illustrationCaption: _illustrationCaptionCtrl.text.trim().isEmpty
          ? null
          : _illustrationCaptionCtrl.text.trim(),
      illustrationFit: _illustrationFit,
      illustrationSize: _illustrationSize,
      illustrationFrame: _illustrationFrame,
      sectionOrder: List.unmodifiable(_sectionOrder),
      sectionTitles: Map.unmodifiable(_sectionTitles),
      hiddenSections: Set.unmodifiable(_hiddenSections),
      redactedIllustrationText: _redactedIllustrationCtrl.text.trim().isEmpty
          ? null
          : _redactedIllustrationCtrl.text.trim(),
      memorandums: _collectedMemorandums(),
      memorandumsHidden: _memorandumsHidden,
      backdropStyle: _backdropStyle.isCustomized ? _backdropStyle : null,
      authorId: baseArt?.authorId ?? user.uid,
      status: status,
      visibility: baseArt?.visibility ?? ArtifactVisibility.public,
      isOfficialCanon: baseArt?.isOfficialCanon ?? false,
      upvotes: baseArt?.upvotes ?? 0,
      downvotes: baseArt?.downvotes ?? 0,
      downvoteThreshold: baseArt?.downvoteThreshold ?? -10,
      updatedAt: DateTime.now(),
    );
  }

  LoreEntry _buildLorePayload(
    AppUser user, {
    required ArtifactStatus status,
  }) {
    final baseLore = widget.initialLoreEntry;
    final attrs = <String, String>{};
    final attrOrder = <String>[];
    final hidden = Set<String>.from(_loreHiddenFields);
    for (final field in _loreAttributes) {
      final label = field.effectiveLabel;
      if (label.isEmpty) continue;
      if (field.hidden) {
        hidden.add(label);
      } else {
        hidden.remove(label);
      }
      final v = field.valueCtrl.text.trim();
      if (v.isNotEmpty) {
        attrs[label] = v;
        if (!attrOrder.contains(label)) attrOrder.add(label);
      }
    }
    return LoreEntry(
      id: _draftDocId ?? baseLore?.id ?? '',
      division: _division,
      entryNumber: baseLore?.entryNumber,
      entryCode: baseLore?.entryCode ??
          (status == ArtifactStatus.draft ? 'DRAFT' : 'PENDING'),
      title: _titleCtrl.text.trim(),
      classification: _loreClassificationCtrl.text.trim(),
      originOrDomain: _eraCtrl.text.trim(),
      summary: _descriptionCtrl.text.trim(),
      dossierContent: _chapterCtrl.text,
      attributes: attrs,
      attributeOrder: attrOrder,
      hiddenFields: Set.unmodifiable(hidden),
      loreSectionOrder: List.unmodifiable(_loreSectionOrder),
      memorandums: _collectedMemorandums(),
      sectionTitles: Map.unmodifiable(_sectionTitles),
      memorandumsHidden: _memorandumsHidden,
      backdropStyle: _backdropStyle.isCustomized ? _backdropStyle : null,
      authorId: baseLore?.authorId ?? user.uid,
      status: status,
      isOfficialCanon: baseLore?.isOfficialCanon ?? false,
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _saveDraft() async {
    if (_savingDraft || _submitting || _isPublishedRevision) return;
    final ready = ref.read(firebaseReadyProvider);
    final user = ref.read(currentUserProvider).valueOrNull;

    if (ready && user != null && user.canCreateLogs) {
      setState(() {
        _savingDraft = true;
        _validationError = null;
      });
      try {
        final fs = ref.read(firestoreServiceProvider);
        if (_division == ArchiveDivision.artifacts) {
          final draftArtifact = _buildArtifactPayload(
            user,
            status: ArtifactStatus.draft,
          );
          _draftDocId = await fs.saveSubmission(draftArtifact);
        } else {
          final draftLore = _buildLorePayload(
            user,
            status: ArtifactStatus.draft,
          );
          _draftDocId = await fs.saveLoreSubmission(draftLore);
        }
        try {
          await ref.read(vaultLocalServiceProvider).clearLocalDraft();
        } catch (_) {}
        if (!mounted) return;
        showCodexToast(context, 'Draft saved');
        Navigator.of(context).pop();
      } catch (e) {
        if (!mounted) return;
        setState(() => _validationError = e.toString());
      } finally {
        if (mounted) setState(() => _savingDraft = false);
      }
      return;
    }

    final attrs = <String, String>{};
    final attrOrder = <String>[];
    final hidden = Set<String>.from(_loreHiddenFields);
    for (final field in _loreAttributes) {
      final label = field.effectiveLabel;
      if (label.isEmpty) continue;
      if (field.hidden) {
        hidden.add(label);
      } else {
        hidden.remove(label);
      }
      final v = field.valueCtrl.text.trim();
      if (v.isNotEmpty) {
        attrs[label] = v;
        if (!attrOrder.contains(label)) attrOrder.add(label);
      }
    }
    final rawClass = _anomalyClassCtrl.text.trim();
    final loreClass = _loreClassificationCtrl.text.trim();
    await ref.read(vaultLocalServiceProvider).saveLocalDraft({
      'division': _division.name,
      'title': _titleCtrl.text.trim(),
      'description': _descriptionCtrl.text.trim(),
      'recovery': _recoveryCtrl.text.trim(),
      'chapter': _chapterCtrl.text,
      'anomalyClass': rawClass.isEmpty ? _anomalyClass?.label : rawClass,
      if (loreClass.isNotEmpty) 'loreClassification': loreClass,
      'era': _eraCtrl.text.trim(),
      'attributes': attrs,
      if (attrOrder.isNotEmpty) 'attributeOrder': attrOrder,
      if (hidden.isNotEmpty) 'hiddenFields': hidden.toList(),
      'loreSectionOrder': _loreSectionOrder,
      'stagedBase64': _stagedBase64,
      'sectionOrder': _sectionOrder.map((s) => s.key).toList(),
      if (_sectionTitles.isNotEmpty) 'sectionTitles': _sectionTitles,
      if (_hiddenSections.isNotEmpty)
        'hiddenSections': _hiddenSections.map((s) => s.key).toList(),
      if (_redactedIllustrationCtrl.text.trim().isNotEmpty)
        'redactedIllustrationText': _redactedIllustrationCtrl.text.trim(),
      if (_illustrationCaptionCtrl.text.trim().isNotEmpty)
        'illustrationCaption': _illustrationCaptionCtrl.text.trim(),
      'illustrationFit': _illustrationFit.key,
      'illustrationSize': _illustrationSize.key,
      'illustrationFrame': _illustrationFrame.key,
      'memorandums': _collectedMemorandums(),
      if (_memorandumsHidden) 'memorandumsHidden': true,
      if (_backdropStyle.isCustomized) 'backdropStyle': _backdropStyle.toMap(),
    });
    if (!mounted) return;
    showCodexToast(context, 'Draft saved on this device');
    Navigator.of(context).pop();
  }

  Future<void> _submitForReview() async {
    if (!_validateForm()) return;
    final user = ref.read(currentUserProvider).valueOrNull;
    if (user == null) return;
    if (!_isEditingExisting && !user.canCreateLogs) {
      setState(
        () => _validationError =
            'Reach Level 2 (${CodexTruthPoints.level2Threshold} Truth Points) before creating new logs.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final fs = ref.read(firestoreServiceProvider);
      final isNewOrFromDraft =
          !_isEditingExisting ||
          widget.initialArtifact?.status == ArtifactStatus.draft ||
          widget.initialLoreEntry?.status == ArtifactStatus.draft;
      String? createdDocId;
      if (_division == ArchiveDivision.artifacts) {
        final baseArt = widget.initialArtifact;
        final artifact = _buildArtifactPayload(
          user,
          status: baseArt?.status ?? ArtifactStatus.pending,
        );

        if (_isPublishedRevision) {
          await fs.submitPublishedArtifactRevision(artifact);
        } else {
          createdDocId = await fs.saveSubmission(
            artifact.copyWith(
              status: ArtifactStatus.pending,
              isOfficialCanon: false,
            ),
          );
          try {
            await ref.read(vaultLocalServiceProvider).clearLocalDraft();
          } catch (_) {}
        }
      } else {
        final baseLore = widget.initialLoreEntry;
        final entry = _buildLorePayload(
          user,
          status: baseLore?.status ?? ArtifactStatus.pending,
        );
        if (_isPublishedRevision) {
          await fs.submitPublishedLoreRevision(entry);
        } else {
          createdDocId = await fs.saveLoreSubmission(
            entry.copyWith(
              entryCode: 'PENDING',
              status: ArtifactStatus.pending,
              isOfficialCanon: false,
            ),
          );
          try {
            await ref.read(vaultLocalServiceProvider).clearLocalDraft();
          } catch (_) {}
        }
      }

      var awardedTp = 0;
      if (isNewOrFromDraft &&
          createdDocId != null &&
          ref.read(firebaseReadyProvider)) {
        try {
          awardedTp = await fs.awardTruthPointsOnce(
            userId: user.uid,
            claimKey: CodexTruthPoints.createLogClaim(
              _division.name,
              createdDocId,
            ),
            points: CodexTruthPoints.logCreate,
          );
        } catch (_) {}
      }

      if (!mounted) return;
      showCodexToast(
        context,
        _isPublishedRevision
            ? 'Revision submitted for Council review'
            : awardedTp > 0
            ? 'Submitted for review · +$awardedTp Truth Points'
            : 'Submitted for review',
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _validationError = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _reorderSections(int oldIndex, int newIndex) {
    setState(() {
      final moved = _sectionOrder.removeAt(oldIndex);
      _sectionOrder.insert(newIndex, moved);
    });
  }

  void _moveSectionBy(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _sectionOrder.length) return;
    setState(() {
      final moved = _sectionOrder.removeAt(index);
      _sectionOrder.insert(target, moved);
    });
  }

  List<String> _buildEraSuggestions() {
    final base =
        ref.watch(loreConfigProvider).valueOrNull?.historicalOrigins ??
        const ['Ancient Egypt', 'Rome', 'Athens', 'Multiverse'];
    final arts = ref.watch(approvedArtifactsProvider).valueOrNull ?? const [];
    if (identical(base, _lastEraBase) && identical(arts, _lastEraArts)) {
      return _cachedEraSuggestions;
    }
    final seen = <String>{};
    final result = <String>[];

    void addOrigin(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;
      if (seen.add(trimmed.toLowerCase())) result.add(trimmed);
    }

    for (final origin in base) {
      addOrigin(origin);
    }
    for (final art in arts) {
      addOrigin(art.historicalOrigin);
    }
    _lastEraBase = base;
    _lastEraArts = arts;
    _cachedEraSuggestions = result;
    return result;
  }

  List<String> _buildAnomalyClassSuggestions() {
    final base =
        ref.watch(loreConfigProvider).valueOrNull?.anomalyClasses ?? const [];
    final arts = ref.watch(approvedArtifactsProvider).valueOrNull ?? const [];
    if (identical(base, _lastClassBase) && identical(arts, _lastClassArts)) {
      return _cachedClassSuggestions;
    }
    final baseLabels = {
      for (final c in AnomalyClass.values) c.label.toLowerCase(),
    };
    final seen = <String>{};
    final result = <String>[];

    void addClass(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;
      final lower = trimmed.toLowerCase();
      if (baseLabels.contains(lower)) return;
      if (seen.add(lower)) result.add(trimmed);
    }

    for (final cls in base) {
      addClass(cls);
    }
    for (final art in arts) {
      addClass(art.anomalyClassDisplay);
    }
    addClass('Beneficial/Limited');
    addClass('Cursed/Non-Discriminatory');
    addClass('???');
    _lastClassBase = base;
    _lastClassArts = arts;
    _cachedClassSuggestions = result;
    return result;
  }

  List<String> _buildLoreClassificationSuggestions() {
    if (_division == ArchiveDivision.artifacts) return const [];
    final entries =
        ref.watch(loreDivisionEntriesProvider(_division)).valueOrNull ??
        const [];
    if (_lastLoreSugDivision == _division &&
        identical(entries, _lastLoreSugEntries)) {
      return _cachedLoreClassSuggestions;
    }
    final baseSet = {
      for (final o in _division.classificationOptions) o.toLowerCase(),
    };
    final seen = <String>{};
    final out = <String>[];
    void addSuggestion(String raw) {
      final t = raw.trim();
      if (t.isEmpty) return;
      final lower = t.toLowerCase();
      if (baseSet.contains(lower)) return;
      if (seen.add(lower)) out.add(t);
    }

    for (final entry in entries) {
      addSuggestion(entry.classification);
    }
    addSuggestion('???');
    _lastLoreSugDivision = _division;
    _lastLoreSugEntries = entries;
    _cachedLoreClassSuggestions = out;
    return out;
  }

  String _resolvedLoreTitle(String key, String defaultLabel) {
    final custom = _sectionTitles[key]?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : defaultLabel;
  }

  void _toggleLoreFieldHidden(String key) {
    setState(() {
      if (!_loreHiddenFields.remove(key)) {
        _loreHiddenFields.add(key);
      }
      _validationError = null;
    });
  }

  void _moveLoreSectionBy(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _loreSectionOrder.length) return;
    setState(() {
      final moved = _loreSectionOrder.removeAt(index);
      _loreSectionOrder.insert(target, moved);
    });
  }

  Future<void> _renameLoreAttribute(int index) async {
    if (index < 0 || index >= _loreAttributes.length) return;
    final field = _loreAttributes[index];
    final next = await showCodexRenameDialog(
      context,
      currentCustomTitle: field.labelCtrl.text.trim(),
      defaultLabel: field.effectiveLabel.isEmpty ? 'Field Label' : field.effectiveLabel,
      dialogTitle: 'CUSTOMIZE FIELD NAME',
    );
    if (next == null || !mounted) return;
    final trimmed = next.trim();
    if (trimmed.isEmpty) return;
    final duplicate = _loreAttributes.asMap().entries.any(
      (e) => e.key != index && e.value.effectiveLabel.toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) {
      showCodexToast(context, 'Field "$trimmed" already exists');
      return;
    }
    setState(() {
      if (field.hidden && _loreHiddenFields.remove(field.effectiveLabel)) {
        _loreHiddenFields.add(trimmed);
      }
      field.labelCtrl.text = trimmed;
    });
  }

  Future<void> _addLoreAttribute() async {
    final existingLower = {
      for (final f in _loreAttributes) f.effectiveLabel.toLowerCase(),
    };
    final missingPresets = [
      for (final k in _division.attributeKeys)
        if (!existingLower.contains(k.toLowerCase())) k,
    ];
    final nextName = await _showAddLoreFieldDialog(
      context,
      suggestions: missingPresets,
    );
    if (nextName == null || !mounted) return;
    final trimmed = nextName.trim();
    if (trimmed.isEmpty) return;
    if (existingLower.contains(trimmed.toLowerCase())) {
      showCodexToast(context, 'Field "$trimmed" already exists');
      return;
    }
    setState(() {
      _loreAttributes.add(_LoreAttributeField(label: trimmed, value: ''));
    });
  }

  void _moveLoreAttribute(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _loreAttributes.length) return;
    setState(() {
      final moved = _loreAttributes.removeAt(index);
      _loreAttributes.insert(target, moved);
    });
  }

  void _toggleLoreAttributeHidden(int index) {
    if (index < 0 || index >= _loreAttributes.length) return;
    setState(() {
      final f = _loreAttributes[index];
      f.hidden = !f.hidden;
      final label = f.effectiveLabel;
      if (label.isNotEmpty) {
        if (f.hidden) {
          _loreHiddenFields.add(label);
        } else {
          _loreHiddenFields.remove(label);
        }
      }
    });
  }

  void _removeLoreAttribute(int index) {
    if (index < 0 || index >= _loreAttributes.length) return;
    setState(() {
      final removed = _loreAttributes.removeAt(index);
      _loreHiddenFields.remove(removed.effectiveLabel);
      removed.dispose();
    });
  }

  String _resolvedSectionTitle(ArtifactSection section) {
    final custom = _sectionTitles[section.key]?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : section.label;
  }

  Future<void> _renameSection(ArtifactSection section) => _renameTitleKey(
    key: section.key,
    defaultLabel: section.label,
    dialogTitle: 'CUSTOMIZE SECTION TITLE',
  );

  Future<void> _renameTitleKey({
    required String key,
    required String defaultLabel,
    String dialogTitle = 'CUSTOMIZE SECTION TITLE',
  }) async {
    final next = await showCodexRenameDialog(
      context,
      currentCustomTitle: _sectionTitles[key] ?? '',
      defaultLabel: defaultLabel,
      dialogTitle: dialogTitle,
    );
    if (next == null || !mounted) return;
    setState(() {
      final trimmed = next.trim();
      if (trimmed.isEmpty) {
        _sectionTitles.remove(key);
      } else {
        _sectionTitles[key] = trimmed;
      }
    });
  }

  String _memorandumsSectionTitle() {
    final custom = _sectionTitles['memorandums']?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : 'MEMORANDUMS';
  }

  String _memorandumItemTitle(int index) {
    final custom = _sectionTitles['memorandum_$index']?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    return 'MEMORANDUM ${(index + 1).toString().padLeft(2, '0')}';
  }

  void _toggleSectionVisibility(ArtifactSection section) {
    if (!section.isCustomizable) return;
    setState(() {
      if (!_hiddenSections.remove(section)) {
        _hiddenSections.add(section);
      }
      _validationError = null;
    });
  }

  VoidCallback? _fullscreenHandlerFor(
    ArtifactSection section,
    double baseFontSize,
  ) {
    if (_hiddenSections.contains(section)) return null;
    final displayTitle = _resolvedSectionTitle(section);
    return switch (section) {
      ArtifactSection.description => () => openCodexFullscreenEditor(
        context,
        title: displayTitle,
        subtitle: 'Archive summary · rich markup',
        controller: _descriptionCtrl,
        baseFontSize: baseFontSize,
        richHeaderLabel: displayTitle,
        hintText: 'Briefly describe what is recorded across these logs…',
        textStyle: CodexTypography.body(context.codex.textPrimary),
      ),
      ArtifactSection.recovery => () => openCodexFullscreenEditor(
        context,
        title: displayTitle,
        subtitle: 'Field recovery account · rich markup',
        controller: _recoveryCtrl,
        baseFontSize: baseFontSize,
        richHeaderLabel: displayTitle,
        hintText: 'Where it was found, who held it, what was lost…',
        textStyle: CodexTypography.textArea(context.codex.textPrimary),
      ),
      ArtifactSection.chapter || ArtifactSection.illustration => null,
    };
  }

  Widget _buildSectionBody(ArtifactSection section, double baseFontSize) =>
      switch (section) {
        ArtifactSection.description => CodexMarkupField(
          controller: _descriptionCtrl,
          baseFontSize: baseFontSize,
          minLines: 3,
          maxLines: 8,
          hintText: 'Briefly describe what is recorded across these logs…',
          textStyle: CodexTypography.body(context.codex.textPrimary),
          toolbarKey: ref.read(codexTourProvider).studioStoryToolsKey,
          previewMode: _previewSections.contains(ArtifactSection.description),
          onTogglePreview: () => setState(() {
            if (!_previewSections.remove(ArtifactSection.description)) {
              _previewSections.add(ArtifactSection.description);
            }
          }),
        ),
        ArtifactSection.recovery => CodexMarkupField(
          controller: _recoveryCtrl,
          baseFontSize: baseFontSize,
          minLines: 5,
          maxLines: 10,
          hintText: 'Where it was found, who held it, what was lost…',
          textStyle: CodexTypography.textArea(context.codex.textPrimary),
          previewMode: _previewSections.contains(ArtifactSection.recovery),
          onTogglePreview: () => setState(() {
            if (!_previewSections.remove(ArtifactSection.recovery)) {
              _previewSections.add(ArtifactSection.recovery);
            }
          }),
        ),
        ArtifactSection.chapter => ChapterComposer(
          controller: _chapterCtrl,
          baseFontSize: baseFontSize,
          onToggleFullscreen: () => openCodexFullscreenEditor(
            context,
            title: 'Discoverer POV Chapter',
            subtitle: 'Rich markup & effects',
            controller: _chapterCtrl,
            baseFontSize: baseFontSize,
            richHeaderLabel: 'Discoverer POV chapter',
          ),
        ),
        ArtifactSection.illustration => _IllustrationSectionBody(
          stagedBase64: _stagedBase64,
          redactedCaptionCtrl: _redactedIllustrationCtrl,
          captionCtrl: _illustrationCaptionCtrl,
          baseFontSize: baseFontSize,
          imageFit: _illustrationFit,
          imageSize: _illustrationSize,
          imageFrame: _illustrationFrame,
          anomalyColor: AnomalyClass.colorForLabel(_anomalyClassCtrl.text),
          onChangeFit: (v) => setState(() => _illustrationFit = v),
          onChangeSize: (v) => setState(() => _illustrationSize = v),
          onChangeFrame: (v) => setState(() => _illustrationFrame = v),
          onAttach: _pickIllustration,
          onCrop: _cropCurrentIllustration,
          onRemove: () => setState(() {
            _stagedBase64 = null;
            _rawIllustrationBytes = null;
          }),
        ),
      };

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    ref.watch(currentUserProvider);
    final classSuggestions = _buildAnomalyClassSuggestions();
    final eraSuggestions = _buildEraSuggestions();
    final loreClassSuggestions = _buildLoreClassificationSuggestions();
    final baseFontSize = ref.watch(readerFontSizeProvider);

    return Scaffold(
      backgroundColor: p.background,
      body: CodexAmbientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CodexIconPillButton(
                          label: '‹ Cancel',
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isPublishedRevision
                                    ? 'SUBMIT REVISION'
                                    : (widget.initialArtifact != null ||
                                          widget.initialLoreEntry != null)
                                    ? 'REVISE TRANSCRIPTION'
                                    : 'NEW TRANSCRIPTION',
                                style: CodexTypography.screenTitle(
                                  p.textPrimary,
                                ).copyWith(letterSpacing: 1.4),
                              ),
                              Text(
                                _isPublishedRevision
                                    ? 'Live published version stays active until Council approves your edits'
                                    : 'Set identity, dynamic era, and arrange dossier sections freely',
                                style: CodexTypography.metadata(p.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (widget.initialArtifact == null &&
                        widget.initialLoreEntry == null) ...[
                      Wrap(
                        key: ref.read(codexTourProvider).studioDivisionChipsKey,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final div in ArchiveDivision.values)
                            CodexChip(
                              label: '${div.glyph} ${div.label}',
                              selected: _division == div,
                              dotColor: div.accentColor,
                              onTap: () => _selectDivision(div),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_division == ArchiveDivision.artifacts) ...[
                      _IdentityCard(
                        titleCtrl: _titleCtrl,
                        anomalyClassCtrl: _anomalyClassCtrl,
                        eraCtrl: _eraCtrl,
                        anomalyClass: _anomalyClass,
                        classSuggestions: classSuggestions,
                        eraSuggestions: eraSuggestions,
                        onSelectClass: (c) {
                          final current = _anomalyClassCtrl.text.trim();
                          if (current.toLowerCase() == c.label.toLowerCase()) {
                            _anomalyClassCtrl.clear();
                            setState(() => _anomalyClass = null);
                            return;
                          }
                          final updated = AnomalyClass.applyBaseSelection(
                            _anomalyClassCtrl.text,
                            c,
                          );
                          _anomalyClassCtrl.value = TextEditingValue(
                            text: updated,
                            selection: TextSelection.collapsed(
                              offset: updated.length,
                            ),
                          );
                          setState(() => _anomalyClass = c);
                        },
                        onSelectClassSuggestion: (cls) {
                          _anomalyClassCtrl.value = TextEditingValue(
                            text: cls,
                            selection: TextSelection.collapsed(
                              offset: cls.length,
                            ),
                          );
                          setState(
                            () =>
                                _anomalyClass = AnomalyClass.tryFromString(cls),
                          );
                        },
                        onSelectEraSuggestion: (era) {
                          _eraCtrl.text = era;
                        },
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'DOSSIER SECTION ORDER',
                              style: CodexTypography.artifactId(p.accent),
                            ),
                          ),
                          Text(
                            'Drag or use ↑ / ↓',
                            style: CodexTypography.metadata(p.textMuted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ReorderableListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        buildDefaultDragHandles: false,
                        onReorderItem: _reorderSections,
                        itemCount: _sectionOrder.length,
                        itemBuilder: (ctx, i) {
                          final section = _sectionOrder[i];
                          final isHidden = _hiddenSections.contains(section);
                          return _ReorderableSectionCard(
                            key: ValueKey(section),
                            index: i,
                            total: _sectionOrder.length,
                            section: section,
                            displayTitle: _resolvedSectionTitle(section),
                            isHidden: isHidden,
                            onRename: section.isCustomizable
                                ? () => _renameSection(section)
                                : null,
                            onToggleVisibility: section.isCustomizable
                                ? () => _toggleSectionVisibility(section)
                                : null,
                            onMoveUp:
                                i > 0 ? () => _moveSectionBy(i, -1) : null,
                            onMoveDown: i < _sectionOrder.length - 1
                                ? () => _moveSectionBy(i, 1)
                                : null,
                            onFullscreen: _fullscreenHandlerFor(
                              section,
                              baseFontSize,
                            ),
                            child: _buildSectionBody(section, baseFontSize),
                          );
                        },
                      ),
                    ] else ...[
                      _LoreIdentityCard(
                        division: _division,
                        titleCtrl: _titleCtrl,
                        classificationCtrl: _loreClassificationCtrl,
                        classificationLabel: _resolvedLoreTitle(
                          LoreEntry.classificationKey,
                          'Classification',
                        ),
                        classificationSuggestions: loreClassSuggestions,
                        originLabel: _resolvedLoreTitle(
                          LoreEntry.originFieldKey,
                          _division.originFieldLabel,
                        ),
                        originHidden: _loreHiddenFields.contains(
                          LoreEntry.originFieldKey,
                        ),
                        originPreview: _loreOriginPreview,
                        originCtrl: _eraCtrl,
                        attributes: _loreAttributes,
                        baseFontSize: baseFontSize,
                        onRenameClassification: () => _renameTitleKey(
                          key: LoreEntry.classificationKey,
                          defaultLabel: 'Classification',
                          dialogTitle: 'CUSTOMIZE FIELD NAME',
                        ),
                        onRenameOrigin: () => _renameTitleKey(
                          key: LoreEntry.originFieldKey,
                          defaultLabel: _division.originFieldLabel,
                          dialogTitle: 'CUSTOMIZE FIELD NAME',
                        ),
                        onToggleOriginHidden: () =>
                            _toggleLoreFieldHidden(LoreEntry.originFieldKey),
                        onToggleOriginPreview: () => setState(
                          () => _loreOriginPreview = !_loreOriginPreview,
                        ),
                        onAddAttribute: _addLoreAttribute,
                        onRenameAttribute: _renameLoreAttribute,
                        onMoveAttribute: _moveLoreAttribute,
                        onToggleAttributeHidden: _toggleLoreAttributeHidden,
                        onToggleAttributePreview: (i) => setState(
                          () => _loreAttributes[i].preview =
                              !_loreAttributes[i].preview,
                        ),
                        onRemoveAttribute: _removeLoreAttribute,
                      ),
                      const SizedBox(height: 12),
                      for (var i = 0; i < _loreSectionOrder.length; i++) ...[
                        if (_loreSectionOrder[i] == ArchiveDivision.loreSectionSummary)
                          _LoreSectionCard(
                            key: const ValueKey(LoreEntry.summarySectionKey),
                            index: i,
                            title: _resolvedLoreTitle(
                              LoreEntry.summarySectionKey,
                              'Summary',
                            ),
                            isHidden: _loreHiddenFields.contains(
                              LoreEntry.summarySectionKey,
                            ),
                            onRename: () => _renameTitleKey(
                              key: LoreEntry.summarySectionKey,
                              defaultLabel: 'SYNOPSIS',
                              dialogTitle: 'CUSTOMIZE SECTION TITLE',
                            ),
                            onToggleVisibility: () => _toggleLoreFieldHidden(
                              LoreEntry.summarySectionKey,
                            ),
                            onMoveUp: i > 0 ? () => _moveLoreSectionBy(i, -1) : null,
                            onMoveDown: i < _loreSectionOrder.length - 1
                                ? () => _moveLoreSectionBy(i, 1)
                                : null,
                            onFullscreen: _loreHiddenFields.contains(
                                  LoreEntry.summarySectionKey,
                                )
                                ? null
                                : () => openCodexFullscreenEditor(
                                    context,
                                    title: _resolvedLoreTitle(
                                      LoreEntry.summarySectionKey,
                                      'Summary',
                                    ),
                                    subtitle: '${_division.label} index summary · rich markup',
                                    controller: _descriptionCtrl,
                                    baseFontSize: baseFontSize,
                                    richHeaderLabel: _resolvedLoreTitle(
                                      LoreEntry.summarySectionKey,
                                      'Summary',
                                    ),
                                    hintText:
                                        'Concise summary shown in the Archive index…',
                                    textStyle: CodexTypography.body(p.textPrimary),
                                  ),
                            child: CodexMarkupField(
                              controller: _descriptionCtrl,
                              baseFontSize: baseFontSize,
                              minLines: 3,
                              maxLines: 8,
                              hintText:
                                  'Concise summary shown in the Archive index…',
                              textStyle: CodexTypography.body(p.textPrimary),
                              toolbarKey: ref
                                  .read(codexTourProvider)
                                  .studioStoryToolsKey,
                              previewMode: _loreSummaryPreview,
                              onTogglePreview: () => setState(
                                () => _loreSummaryPreview = !_loreSummaryPreview,
                              ),
                            ),
                          )
                        else
                          _LoreSectionCard(
                            key: const ValueKey(LoreEntry.dossierSectionKey),
                            index: i,
                            title: _resolvedLoreTitle(
                              LoreEntry.dossierSectionKey,
                              'Dossier Entry',
                            ),
                            onRename: () => _renameTitleKey(
                              key: LoreEntry.dossierSectionKey,
                              defaultLabel: 'ARCHIVED DOSSIER',
                              dialogTitle: 'CUSTOMIZE SECTION TITLE',
                            ),
                            onMoveUp: i > 0 ? () => _moveLoreSectionBy(i, -1) : null,
                            onMoveDown: i < _loreSectionOrder.length - 1
                                ? () => _moveLoreSectionBy(i, 1)
                                : null,
                            child: ChapterComposer(
                              controller: _chapterCtrl,
                              baseFontSize: baseFontSize,
                              headerLabel: 'Dossier narrative',
                              onToggleFullscreen: () => openCodexFullscreenEditor(
                                context,
                                title: _resolvedLoreTitle(
                                  LoreEntry.dossierSectionKey,
                                  'Dossier Entry',
                                ),
                                subtitle: '${_division.label} narrative',
                                controller: _chapterCtrl,
                                baseFontSize: baseFontSize,
                                richHeaderLabel: 'Dossier narrative',
                              ),
                            ),
                          ),
                      ],
                    ],
                    const SizedBox(height: 14),
                    BackdropCustomizerSection(
                      headerKey: ref.read(codexTourProvider).studioBackdropKey,
                      style: _backdropStyle,
                      titleListenable: _titleCtrl,
                      onChanged: (next) => _backdropStyle = next,
                    ),
                    const SizedBox(height: 14),
                    MemorandumEditorSection(
                      controllers: _memorandumCtrls,
                      sectionTitle: _memorandumsSectionTitle(),
                      itemTitleForIndex: _memorandumItemTitle,
                      hidden: _memorandumsHidden,
                      baseFontSize: baseFontSize,
                      onRenameSection: () => _renameTitleKey(
                        key: 'memorandums',
                        defaultLabel: 'MEMORANDUMS',
                        dialogTitle: 'CUSTOMIZE MEMORANDUMS TITLE',
                      ),
                      onRenameItem: (i) => _renameTitleKey(
                        key: 'memorandum_$i',
                        defaultLabel:
                            'MEMORANDUM ${(i + 1).toString().padLeft(2, '0')}',
                        dialogTitle: 'CUSTOMIZE MEMORANDUM TITLE',
                      ),
                      onToggleHidden: () => setState(
                        () => _memorandumsHidden = !_memorandumsHidden,
                      ),
                      onAdd: _addMemorandum,
                      onRemove: _removeMemorandum,
                      onFullscreen: (i) => openCodexFullscreenEditor(
                        context,
                        title: _memorandumItemTitle(i),
                        subtitle: 'Field addendum · rich markup',
                        controller: _memorandumCtrls[i],
                        baseFontSize: baseFontSize,
                        richHeaderLabel: _memorandumItemTitle(i),
                        hintText:
                            'Enter agent report, interview transcript, The Sages research update, or status note…',
                        textStyle: CodexTypography.body(p.textPrimary),
                      ),
                    ),
                    if (_validationError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _validationError!,
                        style: CodexTypography.metadata(p.danger),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Column(
                      key: ref.read(codexTourProvider).studioSubmitActionsKey,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: CodexButton(
                                label: 'Cancel',
                                filled: false,
                                mutedOutline: true,
                                onTap: () => Navigator.of(context).pop(),
                              ),
                            ),
                            if (!_isPublishedRevision) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: CodexButton(
                                  label: _savingDraft ? 'Saving...' : 'Save draft',
                                  filled: false,
                                  onTap:
                                      (_savingDraft || _submitting)
                                          ? null
                                          : _saveDraft,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        CodexButton(
                          label: _submitting
                              ? 'Submitting...'
                              : _isPublishedRevision
                              ? 'Submit revision for review'
                              : 'Submit for review',
                          onTap:
                              (_submitting || _savingDraft)
                                  ? null
                                  : _submitForReview,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({
    required this.titleCtrl,
    required this.anomalyClassCtrl,
    required this.eraCtrl,
    required this.anomalyClass,
    required this.classSuggestions,
    required this.eraSuggestions,
    required this.onSelectClass,
    required this.onSelectClassSuggestion,
    required this.onSelectEraSuggestion,
  });

  final TextEditingController titleCtrl;
  final TextEditingController anomalyClassCtrl;
  final TextEditingController eraCtrl;
  final AnomalyClass? anomalyClass;
  final List<String> classSuggestions;
  final List<String> eraSuggestions;
  final ValueChanged<AnomalyClass> onSelectClass;
  final ValueChanged<String> onSelectClassSuggestion;
  final ValueChanged<String> onSelectEraSuggestion;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;

    return RepaintBoundary(
      child: CodexSectionCard(
        padding: const EdgeInsets.all(16),
        showGlow: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Artifact title', style: CodexTypography.chip(p.textMuted)),
            const SizedBox(height: 6),
            TextField(
              controller: titleCtrl,
              style: CodexTypography.body(p.textPrimary),
              decoration: const InputDecoration(
                hintText: 'e.g. The Silent Astrolabe',
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Anomaly class (any or preset)',
              style: CodexTypography.chip(p.textMuted),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: anomalyClassCtrl,
              style: CodexTypography.body(p.textPrimary),
              decoration: const InputDecoration(
                hintText:
                    'Enter any class (e.g. ???, Beneficial/Limited, Cursed/Non-Discriminatory)...',
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in AnomalyClass.values)
                  CodexChip(
                    label: c.label,
                    selected: anomalyClass == c,
                    dotColor: c.color,
                    onTap: () => onSelectClass(c),
                  ),
              ],
            ),
            if (classSuggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: anomalyClassCtrl,
                builder: (_, val, _) {
                  final currentClass = val.text.trim().toLowerCase();
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final cls in classSuggestions)
                        CodexChip(
                          label: cls,
                          selected: currentClass == cls.toLowerCase(),
                          dotColor: AnomalyClass.colorForLabel(cls),
                          onTap: () => onSelectClassSuggestion(cls),
                        ),
                    ],
                  );
                },
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Era / Origin (anywhere)',
              style: CodexTypography.chip(p.textMuted),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: eraCtrl,
              style: CodexTypography.body(p.textPrimary),
              decoration: const InputDecoration(
                hintText:
                    'Enter any era, year, or place (e.g. 1920s London, Outer Rim)...',
              ),
            ),
            if (eraSuggestions.isNotEmpty) ...[
              const SizedBox(height: 8),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: eraCtrl,
                builder: (_, val, _) {
                  final currentEra = val.text.trim().toLowerCase();
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final era in eraSuggestions)
                        CodexChip(
                          label: era,
                          selected: currentEra == era.toLowerCase(),
                          onTap: () => onSelectEraSuggestion(era),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReorderableSectionCard extends StatelessWidget {
  const _ReorderableSectionCard({
    super.key,
    required this.index,
    required this.total,
    required this.section,
    required this.displayTitle,
    this.isHidden = false,
    this.onRename,
    this.onToggleVisibility,
    required this.onMoveUp,
    required this.onMoveDown,
    this.onFullscreen,
    required this.child,
  });

  final int index;
  final int total;
  final ArtifactSection section;
  final String displayTitle;
  final bool isHidden;
  final VoidCallback? onRename;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onFullscreen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.only(bottom: index < total - 1 ? 12 : 0),
        child: CodexSectionCard(
          padding: const EdgeInsets.all(16),
          showGlow: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.grab,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Icon(
                          Icons.drag_indicator,
                          size: 18,
                          color: p.textMuted,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${index + 1} · $displayTitle',
                      style: CodexTypography.chip(
                        isHidden ? p.textMuted : p.accent,
                      ),
                    ),
                  ),
                  if (onRename != null)
                    IconButton(
                      tooltip: 'Rename ${section.label}',
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      color: p.textMuted,
                      onPressed: onRename,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  if (onToggleVisibility != null)
                    IconButton(
                      tooltip: isHidden
                          ? 'Show ${section.label}'
                          : 'Hide ${section.label}',
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      color: isHidden ? p.textMuted : p.accent,
                      onPressed: onToggleVisibility,
                      icon: Icon(
                        isHidden
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  if (onFullscreen != null)
                    IconButton(
                      tooltip: 'Open ${section.label} fullscreen',
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      color: p.textPrimary,
                      onPressed: onFullscreen,
                      icon: const Icon(Icons.open_in_full),
                    ),
                  IconButton(
                    tooltip: 'Move ${section.label} up',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    color: onMoveUp != null ? p.textPrimary : p.border,
                    onPressed: onMoveUp,
                    icon: const Icon(Icons.arrow_upward),
                  ),
                  IconButton(
                    tooltip: 'Move ${section.label} down',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    color: onMoveDown != null ? p.textPrimary : p.border,
                    onPressed: onMoveDown,
                    icon: const Icon(Icons.arrow_downward),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (isHidden)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Hidden from readers for this story.',
                        style: CodexTypography.metadata(p.textMuted),
                      ),
                    ),
                    if (onToggleVisibility != null)
                      CodexIconPillButton(
                        label: 'Show',
                        onTap: onToggleVisibility!,
                      ),
                  ],
                )
              else
                child,
            ],
          ),
        ),
      ),
    );
  }
}

class _IllustrationSectionBody extends StatelessWidget {
  const _IllustrationSectionBody({
    required this.stagedBase64,
    required this.redactedCaptionCtrl,
    required this.captionCtrl,
    required this.baseFontSize,
    required this.imageFit,
    required this.imageSize,
    required this.imageFrame,
    required this.anomalyColor,
    required this.onChangeFit,
    required this.onChangeSize,
    required this.onChangeFrame,
    required this.onAttach,
    required this.onCrop,
    required this.onRemove,
  });

  final String? stagedBase64;
  final TextEditingController redactedCaptionCtrl;
  final CodexMarkupEditingController captionCtrl;
  final double baseFontSize;
  final ArtifactImageFit imageFit;
  final ArtifactImageSize imageSize;
  final ArtifactImageFrameStyle imageFrame;
  final Color anomalyColor;
  final ValueChanged<ArtifactImageFit> onChangeFit;
  final ValueChanged<ArtifactImageSize> onChangeSize;
  final ValueChanged<ArtifactImageFrameStyle> onChangeFrame;
  final VoidCallback onAttach;
  final VoidCallback onCrop;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final hasImage = stagedBase64 != null && stagedBase64!.isNotEmpty;
    Uint8List? bytes;
    if (hasImage) {
      try {
        bytes = base64Decode(stagedBase64!);
      } catch (_) {
        bytes = null;
      }
    }
    final isGif = bytes != null && CodexImageProcessor.isGif(bytes);
    final frameStyle = CodexIllustrationFrame.resolveFrameStyle(
      p,
      imageFrame,
      anomalyColor,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bytes != null) ...[
          CodexIllustrationFrame(
            maxHeight: imageSize.maxHeight,
            borderColor: frameStyle.borderColor,
            showBorder: frameStyle.showBorder,
            fitCover: imageFit == ArtifactImageFit.cover,
            child: Image.memory(
              bytes,
              fit: imageFit == ArtifactImageFit.cover
                  ? BoxFit.cover
                  : BoxFit.contain,
              errorBuilder: (_, _, _) => ValueListenableBuilder<TextEditingValue>(
                valueListenable: redactedCaptionCtrl,
                builder: (_, val, _) =>
                    CorruptedVisionFallback(caption: val.text),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: captionCtrl,
            builder: (_, val, _) {
              final text = val.text.trim();
              if (text.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: CodexRichText(
                  content: text,
                  baseFontSize:
                      (CodexTypography.metadata(p.textMuted).fontSize ?? 13.0) +
                      1.0,
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Text(
            'Stored size: ${CodexImageProcessor.formatByteSize(bytes.lengthInBytes)}'
            '${isGif ? ' · GIF animated' : ''}'
            ' · Cap ${CodexImageProcessor.formatByteSize(isGif ? CodexImageProcessor.hardCeilingBytes : CodexImageProcessor.maxStoredBytes)}',
            style: CodexTypography.metadata(p.textMuted),
          ),
        ] else
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: redactedCaptionCtrl,
            builder: (_, val, _) => CorruptedVisionFallback(caption: val.text),
          ),
        const SizedBox(height: 10),
        if (bytes != null) ...[
          Row(
            children: [
              Expanded(
                child: CodexButton(
                  label: 'Crop',
                  filled: false,
                  onTap: onCrop,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CodexButton(
                  label: 'Replace',
                  filled: false,
                  onTap: onAttach,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CodexButton(
                  label: 'Remove',
                  filled: false,
                  dangerOutline: true,
                  onTap: onRemove,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('IMAGE FIT & HEIGHT', style: CodexTypography.badge(p.accent)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final fit in ArtifactImageFit.values)
                CodexChip(
                  label: fit.label,
                  selected: imageFit == fit,
                  onTap: () => onChangeFit(fit),
                ),
              for (final sz in ArtifactImageSize.values)
                CodexChip(
                  label: sz.label,
                  selected: imageSize == sz,
                  onTap: () => onChangeSize(sz),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text('FRAME STYLE', style: CodexTypography.badge(p.accent)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final frame in ArtifactImageFrameStyle.values)
                CodexChip(
                  label: frame.label,
                  dotColor: frame == ArtifactImageFrameStyle.classified ||
                          frame == ArtifactImageFrameStyle.crimson
                      ? p.danger
                      : frame == ArtifactImageFrameStyle.anomaly
                          ? anomalyColor
                          : null,
                  selected: imageFrame == frame,
                  onTap: () => onChangeFrame(frame),
                ),
            ],
          ),
          const SizedBox(height: 10),
          CodexMarkupField(
            controller: captionCtrl,
            baseFontSize: baseFontSize,
            minLines: 1,
            maxLines: 3,
            hintText: 'Image caption (optional, supports [fx=…] tags)…',
            textStyle: CodexTypography.body(p.textPrimary),
          ),
        ] else ...[
          CodexButton(
            label: 'Attach & crop illustration',
            filled: false,
            onTap: onAttach,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: redactedCaptionCtrl,
            minLines: 1,
            maxLines: 3,
            style: CodexTypography.body(p.textPrimary),
            decoration: const InputDecoration(
              hintText: 'Custom redacted caption (optional)…',
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          'Supports PNG, JPG, WebP (≤360 KB) and animated GIFs (≤600 KB when kept Full Frame in cropper). Without an illustration, readers see the redacted card unless hidden above.',
          style: CodexTypography.metadata(p.textMuted),
        ),
      ],
    );
  }
}

class _LoreSectionCard extends StatelessWidget {
  const _LoreSectionCard({
    super.key,
    required this.index,
    required this.title,
    required this.onRename,
    required this.child,
    this.isHidden = false,
    this.onToggleVisibility,
    this.onMoveUp,
    this.onMoveDown,
    this.onFullscreen,
  });

  final int index;
  final String title;
  final bool isHidden;
  final VoidCallback onRename;
  final VoidCallback? onToggleVisibility;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onFullscreen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: RepaintBoundary(
        child: CodexSectionCard(
          padding: const EdgeInsets.all(14),
          showGlow: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${index + 1} · $title',
                      style: CodexTypography.chip(
                        isHidden ? p.textMuted : p.accent,
                      ),
                    ),
                  ),
                  if (isHidden)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        'Hidden',
                        style: CodexTypography.metadata(p.textMuted),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Rename $title',
                    visualDensity: VisualDensity.compact,
                    iconSize: 17,
                    color: p.textMuted,
                    onPressed: onRename,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  if (onToggleVisibility != null)
                    IconButton(
                      tooltip: isHidden ? 'Show $title' : 'Hide $title',
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      color: isHidden ? p.textMuted : p.accent,
                      onPressed: onToggleVisibility,
                      icon: Icon(
                        isHidden
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  if (onFullscreen != null)
                    IconButton(
                      tooltip: 'Open $title fullscreen',
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      color: p.textPrimary,
                      onPressed: onFullscreen,
                      icon: const Icon(Icons.open_in_full),
                    ),
                  IconButton(
                    tooltip: 'Move section up',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    color: p.textMuted,
                    onPressed: onMoveUp,
                    icon: const Icon(Icons.arrow_upward_rounded),
                  ),
                  IconButton(
                    tooltip: 'Move section down',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    color: p.textMuted,
                    onPressed: onMoveDown,
                    icon: const Icon(Icons.arrow_downward_rounded),
                  ),
                ],
              ),
              if (isHidden)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'This section is hidden from readers while your draft text stays preserved.',
                    style: CodexTypography.metadata(p.textMuted),
                  ),
                )
              else ...[
                const SizedBox(height: 8),
                child,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LoreAttributeField {
  _LoreAttributeField({
    required String label,
    required String value,
    this.hidden = false,
  }) : labelCtrl = TextEditingController(text: label),
       valueCtrl = CodexMarkupEditingController(text: value);

  final TextEditingController labelCtrl;
  final CodexMarkupEditingController valueCtrl;
  bool hidden;
  bool preview = false;

  String get effectiveLabel => labelCtrl.text.trim();

  void dispose() {
    labelCtrl.dispose();
    valueCtrl.dispose();
  }
}

Future<String?> _showAddLoreFieldDialog(
  BuildContext context, {
  required List<String> suggestions,
}) => showDialog<String>(
  context: context,
  builder: (_) => _AddLoreFieldDialog(suggestions: suggestions),
);

class _AddLoreFieldDialog extends StatefulWidget {
  const _AddLoreFieldDialog({required this.suggestions});

  final List<String> suggestions;

  @override
  State<_AddLoreFieldDialog> createState() => _AddLoreFieldDialogState();
}

class _AddLoreFieldDialogState extends State<_AddLoreFieldDialog> {
  final TextEditingController _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ADD DYNAMIC FIELD',
                  style: CodexTypography.cardTitle(p.accent),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _ctrl,
                  autofocus: true,
                  style: CodexTypography.body(p.textPrimary),
                  decoration: const InputDecoration(
                    hintText: 'Field label (e.g. Temporal Drift, Anomaly Threat)...',
                  ),
                  onSubmitted: (v) => Navigator.of(context).pop(v),
                ),
                if (widget.suggestions.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Quick division presets',
                    style: CodexTypography.metadata(p.textMuted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in widget.suggestions)
                        CodexChip(
                          label: s,
                          selected: false,
                          dotColor: p.accent,
                          onTap: () => Navigator.of(context).pop(s),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Cancel',
                        style: CodexTypography.chip(p.textMuted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(_ctrl.text),
                      child: const Text('Add Field'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LoreIdentityCard extends StatelessWidget {
  const _LoreIdentityCard({
    required this.division,
    required this.titleCtrl,
    required this.classificationCtrl,
    required this.classificationLabel,
    required this.classificationSuggestions,
    required this.originLabel,
    required this.originHidden,
    required this.originPreview,
    required this.originCtrl,
    required this.attributes,
    required this.baseFontSize,
    required this.onRenameClassification,
    required this.onRenameOrigin,
    required this.onToggleOriginHidden,
    required this.onToggleOriginPreview,
    required this.onAddAttribute,
    required this.onRenameAttribute,
    required this.onMoveAttribute,
    required this.onToggleAttributeHidden,
    required this.onToggleAttributePreview,
    required this.onRemoveAttribute,
  });

  final ArchiveDivision division;
  final TextEditingController titleCtrl;
  final TextEditingController classificationCtrl;
  final String classificationLabel;
  final List<String> classificationSuggestions;
  final String originLabel;
  final bool originHidden;
  final bool originPreview;
  final CodexMarkupEditingController originCtrl;
  final List<_LoreAttributeField> attributes;
  final double baseFontSize;
  final VoidCallback onRenameClassification;
  final VoidCallback onRenameOrigin;
  final VoidCallback onToggleOriginHidden;
  final VoidCallback onToggleOriginPreview;
  final VoidCallback onAddAttribute;
  final ValueChanged<int> onRenameAttribute;
  final void Function(int index, int delta) onMoveAttribute;
  final ValueChanged<int> onToggleAttributeHidden;
  final ValueChanged<int> onToggleAttributePreview;
  final ValueChanged<int> onRemoveAttribute;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return RepaintBoundary(
      child: CodexSectionCard(
        padding: const EdgeInsets.all(16),
        showGlow: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${division.label} title', style: CodexTypography.chip(p.textMuted)),
            const SizedBox(height: 6),
            TextField(
              controller: titleCtrl,
              style: CodexTypography.body(p.textPrimary),
              decoration: InputDecoration(
                hintText: 'Enter ${division.label.toLowerCase()} name...',
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$classificationLabel (any or preset)',
                    style: CodexTypography.chip(p.textMuted),
                  ),
                ),
                IconButton(
                  tooltip: 'Rename Classification label',
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  color: p.textMuted,
                  onPressed: onRenameClassification,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            const SizedBox(height: 4),
            TextField(
              controller: classificationCtrl,
              style: CodexTypography.body(p.textPrimary),
              decoration: InputDecoration(
                hintText:
                    'Enter any classification (e.g. ???, ${division.classificationOptions.take(2).join('/')})...',
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: classificationCtrl,
              builder: (_, val, _) {
                final current = val.text.trim().toLowerCase();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final option in division.classificationOptions)
                          CodexChip(
                            label: option,
                            selected: current == option.toLowerCase(),
                            dotColor: division.classificationColor(option),
                            onTap: () => classificationCtrl.text = option,
                          ),
                      ],
                    ),
                    if (classificationSuggestions.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final cls in classificationSuggestions)
                            CodexChip(
                              label: cls,
                              selected: current == cls.toLowerCase(),
                              dotColor: division.classificationColor(cls),
                              onTap: () => classificationCtrl.text = cls,
                            ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _LoreDynamicFieldTile(
              label: originLabel,
              hidden: originHidden,
              renameTooltip: 'Rename $originLabel',
              visibilityTooltip: originHidden ? 'Show $originLabel' : 'Hide $originLabel',
              onRename: onRenameOrigin,
              onToggleHidden: onToggleOriginHidden,
              child: CodexMarkupField(
                controller: originCtrl,
                baseFontSize: baseFontSize,
                minLines: 1,
                maxLines: 3,
                hintText: 'Enter ${originLabel.toLowerCase()}...',
                textStyle: CodexTypography.body(p.textPrimary),
                previewMode: originPreview,
                onTogglePreview: onToggleOriginPreview,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'DYNAMIC ATTRIBUTES (${attributes.length})',
                    style: CodexTypography.metadata(p.accent),
                  ),
                ),
                CodexIconPillButton(
                  label: '＋ Add field',
                  onTap: onAddAttribute,
                ),
              ],
            ),
            for (var i = 0; i < attributes.length; i++) ...[
              const SizedBox(height: 10),
              _LoreDynamicFieldTile(
                label: attributes[i].effectiveLabel,
                hidden: attributes[i].hidden,
                renameTooltip: 'Rename ${attributes[i].effectiveLabel}',
                visibilityTooltip: attributes[i].hidden
                    ? 'Show ${attributes[i].effectiveLabel}'
                    : 'Hide ${attributes[i].effectiveLabel}',
                onRename: () => onRenameAttribute(i),
                onToggleHidden: () => onToggleAttributeHidden(i),
                onMoveUp: i > 0 ? () => onMoveAttribute(i, -1) : null,
                onMoveDown:
                    i < attributes.length - 1 ? () => onMoveAttribute(i, 1) : null,
                onRemove: () => onRemoveAttribute(i),
                child: CodexMarkupField(
                  controller: attributes[i].valueCtrl,
                  baseFontSize: baseFontSize,
                  minLines: 1,
                  maxLines: 3,
                  hintText: 'Optional (${attributes[i].effectiveLabel})',
                  textStyle: CodexTypography.body(p.textPrimary),
                  previewMode: attributes[i].preview,
                  onTogglePreview: () => onToggleAttributePreview(i),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LoreDynamicFieldTile extends StatelessWidget {
  const _LoreDynamicFieldTile({
    required this.label,
    required this.hidden,
    required this.renameTooltip,
    required this.visibilityTooltip,
    required this.onRename,
    required this.onToggleHidden,
    required this.child,
    this.onMoveUp,
    this.onMoveDown,
    this.onRemove,
  });

  final String label;
  final bool hidden;
  final String renameTooltip;
  final String visibilityTooltip;
  final VoidCallback onRename;
  final VoidCallback onToggleHidden;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback? onRemove;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: p.background.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hidden ? p.border.withValues(alpha: 0.35) : p.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CodexTypography.chip(
                    hidden ? p.textMuted : p.textPrimary,
                  ),
                ),
              ),
              if (hidden)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(
                    'Hidden',
                    style: CodexTypography.metadata(p.textMuted),
                  ),
                ),
              IconButton(
                tooltip: renameTooltip,
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                color: p.textMuted,
                onPressed: onRename,
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: visibilityTooltip,
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                color: hidden ? p.textMuted : p.accent,
                onPressed: onToggleHidden,
                icon: Icon(
                  hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
              ),
              if (onMoveUp != null || onMoveDown != null) ...[
                IconButton(
                  tooltip: 'Move field up',
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  color: p.textMuted,
                  onPressed: onMoveUp,
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
                IconButton(
                  tooltip: 'Move field down',
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  color: p.textMuted,
                  onPressed: onMoveDown,
                  icon: const Icon(Icons.arrow_downward_rounded),
                ),
              ],
              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove $label',
                  visualDensity: VisualDensity.compact,
                  iconSize: 16,
                  color: p.danger,
                  onPressed: onRemove,
                  icon: const Icon(Icons.close_rounded),
                ),
            ],
          ),
          if (!hidden) ...[
            const SizedBox(height: 6),
            child,
          ],
        ],
      ),
    );
  }
}
