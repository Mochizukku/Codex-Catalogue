import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/markup/codex_markup.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../models/artifact.dart';
import '../../models/lore_config.dart';
import '../../models/lore_entry.dart';
import '../../providers/codex_providers.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_reading_portal.dart';
import '../archive/lore_entry_detail_screen.dart';
import '../reader/reader_screen.dart';

class CouncilScreen extends ConsumerStatefulWidget {
  const CouncilScreen({
    super.key,
    this.initialDivision = ArchiveDivision.artifacts,
  });

  final ArchiveDivision initialDivision;

  @override
  ConsumerState<CouncilScreen> createState() => _CouncilScreenState();
}

class _CouncilScreenState extends ConsumerState<CouncilScreen> {
  late ArchiveDivision _division;
  int _tab = 0; // 0 = Pending, 1 = Published
  String? _selectedId;
  final _numberCtrl = TextEditingController();
  final _queueSearchCtrl = TextEditingController();
  String _queueQuery = '';
  bool _canon = false;
  bool _importantLore = false;
  String? _actionError;
  bool _busy = false;
  bool _userChangedDivision = false;
  bool _autoFocusedPending = false;

  @override
  void initState() {
    super.initState();
    _division = widget.initialDivision;
  }

  @override
  void dispose() {
    _numberCtrl.dispose();
    _queueSearchCtrl.dispose();
    super.dispose();
  }

  void _switchDivision(ArchiveDivision next) {
    _userChangedDivision = true;
    if (_division == next) return;
    setState(() {
      _division = next;
      _tab = 0;
      _selectedId = null;
      _importantLore = false;
      _actionError = null;
      _queueSearchCtrl.clear();
      _queueQuery = '';
    });
  }

  void _switchTab(int nextTab) {
    if (_tab == nextTab) return;
    setState(() {
      _tab = nextTab;
      _selectedId = null;
      _importantLore = false;
      _actionError = null;
      _queueSearchCtrl.clear();
      _queueQuery = '';
    });
  }

  List<_CouncilItem> _filterQueueItems(List<_CouncilItem> items) {
    final q = _queueQuery.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((item) {
      final code = item.assignedNumber != null
          ? Artifact.formatFourDigitNumber(item.assignedNumber!)
          : '';
      return item.title.toLowerCase().contains(q) ||
          item.subtitlePending.toLowerCase().contains(q) ||
          item.subtitlePublished.toLowerCase().contains(q) ||
          item.summaryText.toLowerCase().contains(q) ||
          code.contains(q);
    }).toList();
  }

  void _selectItem(_CouncilItem item, List<_CouncilItem> published) {
    setState(() {
      if (_selectedId == item.id) {
        _selectedId = null;
        _importantLore = false;
        _actionError = null;
      } else {
        _selectedId = item.id;
        final nextNum =
            item.assignedNumber ??
            Artifact.nextAvailableNumber(published.map((e) => e.assignedNumber));
        _importantLore = item.assignedNumber == 0;
        _numberCtrl.text = Artifact.formatFourDigitNumber(nextNum);
        _canon = item.isOfficialCanon;
        _actionError = null;
      }
    });
  }

  void _toggleImportantLore(List<_CouncilItem> published) {
    setState(() {
      _importantLore = !_importantLore;
      _actionError = null;
      if (_importantLore) {
        _numberCtrl.text = '0000';
        _canon = true;
      } else {
        _numberCtrl.text = Artifact.formatFourDigitNumber(
          Artifact.nextAvailableNumber(published.map((e) => e.assignedNumber)),
        );
      }
    });
  }

  void _openPreview(_CouncilItem item) {
    final nav = Navigator.of(context);
    final previewRev = _tab == 0 && item.hasPendingRevision;
    if (item.artifact != null) {
      final target = previewRev
          ? item.artifact!.withPendingRevision()
          : item.artifact!;
      final meta = CodexReadingPortalMetadata.fromArtifact(target);
      Widget buildReader(BuildContext _) => ReaderScreen(
        artifact: target,
        backLabel: '‹ Council',
        previewPendingRevision: previewRev,
      );
      nav.push(
        meta.hasHeavyVisuals
            ? buildCodexReadingRoute(metadata: meta, builder: buildReader)
            : buildCodexSlideRoute(buildReader(context)),
      );
      return;
    }
    if (item.loreEntry != null) {
      final target = previewRev
          ? item.loreEntry!.withPendingRevision()
          : item.loreEntry!;
      final meta = CodexReadingPortalMetadata.fromLoreEntry(target);
      Widget buildDetail(BuildContext _) => LoreEntryDetailScreen(
        entry: target,
        previewPendingRevision: previewRev,
      );
      nav.push(
        meta.hasHeavyVisuals
            ? buildCodexReadingRoute(metadata: meta, builder: buildDetail)
            : buildCodexSlideRoute(buildDetail(context)),
      );
    }
  }

  Future<void> _runModerationAction(
    Future<void> Function() action, {
    required String successToast,
  }) async {
    setState(() {
      _actionError = null;
      _busy = true;
    });

    try {
      await action();
      if (!mounted) return;
      setState(() {
        _selectedId = null;
        _importantLore = false;
      });
      showCodexToast(context, successToast);
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _approve(_CouncilItem item, List<_CouncilItem> published) async {
    final numInput = _numberCtrl.text.trim();
    if (!_importantLore && numInput == '0000') {
      setState(
        () => _actionError =
            '0000 is reserved for important lore logs. Enable "Reserve 0000 (Lore)" to use it.',
      );
      return;
    }
    if (!Artifact.isValidFourDigitNumber(
      numInput,
      allowReservedZero: _importantLore,
    )) {
      setState(
        () => _actionError = 'Enter a 4-digit catalog number (0001–9999).',
      );
      return;
    }

    final number = int.parse(numInput);
    if (number >= 1 &&
        published.any((e) => e.id != item.id && e.assignedNumber == number)) {
      setState(
        () => _actionError =
            '[${_division.formatNumberCode(number)}] is already published.',
      );
      return;
    }

    final formattedCode = _division.formatNumberCode(number);
    await _runModerationAction(() async {
      final fs = ref.read(firestoreServiceProvider);
      if (item.artifact != null) {
        final art = item.artifact!;
        String? rawUrl;
        final staged = item.stagedImageBase64;
        if (staged != null && staged.isNotEmpty) {
          final actor = ref.read(currentUserProvider).valueOrNull;
          if (actor != null && !actor.role.isAdmin) {
            throw StateError(
              'Relic image upload requires Admin or Super Admin clearance.',
            );
          }
          rawUrl = await ref
              .read(githubImageServiceProvider)
              .commitRelicImage(
                artifactNumber: number,
                base64Image: staged,
              );
        }
        await fs.approveArtifact(
          artifact: art,
          artifactNumber: number,
          isOfficialCanon: _canon,
          committedRawUrl: rawUrl,
        );
      } else if (item.loreEntry != null) {
        await fs.approveLoreEntry(
          entry: item.loreEntry!,
          entryNumber: number,
          isOfficialCanon: _canon,
        );
      }
    }, successToast: item.hasPendingRevision
        ? 'Revision [$formattedCode] approved & published'
        : 'Approved [$formattedCode] and published');
  }

  Future<void> _retract(_CouncilItem item) => _runModerationAction(() async {
    final fs = ref.read(firestoreServiceProvider);
    if (item.artifact != null) {
      await fs.retractArtifact(item.id);
    } else {
      await fs.retractLoreEntry(item.division, item.id);
    }
    await fs.removeFeaturedChapter(item.division, item.id);
  }, successToast: 'Retracted to pending queue');

  Future<void> _reject(_CouncilItem item, {bool fromPublished = false}) =>
      _runModerationAction(
        () async {
          final fs = ref.read(firestoreServiceProvider);
          if (!fromPublished && item.hasPendingRevision) {
            return item.artifact != null
                ? fs.rejectArtifactRevision(item.id)
                : fs.rejectLoreRevision(item.division, item.id);
          }
          if (item.artifact != null) {
            await fs.rejectArtifact(item.id);
          } else {
            await fs.rejectLoreEntry(item.division, item.id);
          }
          if (fromPublished) {
            await fs.removeFeaturedChapter(item.division, item.id);
          }
        },
        successToast: (!fromPublished && item.hasPendingRevision)
            ? 'Revision rejected · published log kept'
            : (fromPublished
                  ? 'Retracted and rejected'
                  : 'Submission rejected'),
      );

  Future<void> _confirmDelete(_CouncilItem item) async {
    final p = context.codex;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text(
          'Delete published ${_division == ArchiveDivision.artifacts ? 'artifact' : 'entry'}?',
          style: CodexTypography.button(p.textPrimary),
        ),
        content: Text(
          'Permanently remove "${item.title}" from the Codex? This cannot be undone.',
          style: CodexTypography.body(p.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: CodexTypography.chip(p.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Delete', style: CodexTypography.chip(p.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runModerationAction(() async {
      final fs = ref.read(firestoreServiceProvider);
      if (item.artifact != null) {
        await fs.deleteArtifact(item.id);
      } else {
        await fs.deleteLoreEntry(item.division, item.id);
      }
      await fs.removeFeaturedChapter(item.division, item.id);
    }, successToast: 'Entry deleted permanently');
  }

  Future<void> _toggleFeatured(
    _CouncilItem item,
    List<FeaturedChapterEntry> current,
  ) {
    final entry = item.toFeaturedEntry();
    if (entry == null) return Future.value();
    final exists = current.any(
      (f) => f.division == item.division && f.entryId == item.id,
    );
    final next = exists
        ? current
              .where(
                (f) => !(f.division == item.division && f.entryId == item.id),
              )
              .toList()
        : [...current, entry];
    return _runModerationAction(
      () => ref.read(firestoreServiceProvider).saveFeaturedChapters(next),
      successToast: exists
          ? 'Removed from Featured Chapters'
          : 'Added to Featured Chapters',
    );
  }

  Future<void> _moveFeatured(
    List<FeaturedChapterEntry> current,
    int index,
    int delta,
  ) {
    final target = index + delta;
    if (target < 0 || target >= current.length) return Future.value();
    final next = List.of(current);
    final moved = next.removeAt(index);
    next.insert(target, moved);
    return _runModerationAction(
      () => ref.read(firestoreServiceProvider).saveFeaturedChapters(next),
      successToast: 'Featured order updated',
    );
  }

  void _invalidateAllQueues() {
    ref.invalidate(loreConfigProvider);
    ref.invalidate(allUsersProvider);
    ref.invalidate(pendingArtifactsProvider);
    ref.invalidate(approvedArtifactsProvider);
    for (final div in const [
      ArchiveDivision.realms,
      ArchiveDivision.groupsOfInterest,
      ArchiveDivision.entities,
    ]) {
      ref.invalidate(pendingLoreEntriesProvider(div));
      ref.invalidate(liveApprovedLoreEntriesProvider(div));
    }
  }

  int _divisionPendingCount(ArchiveDivision div) {
    if (div == ArchiveDivision.artifacts) {
      final asyncVal = ref.watch(pendingArtifactsProvider);
      return asyncVal.hasError ? 0 : (asyncVal.valueOrNull?.length ?? 0);
    }
    final asyncVal = ref.watch(pendingLoreEntriesProvider(div));
    return asyncVal.hasError ? 0 : (asyncVal.valueOrNull?.length ?? 0);
  }

  (
    AsyncValue<List<_CouncilItem>>,
    AsyncValue<List<_CouncilItem>>,
  ) _watchDivisionQueues() {
    if (_division == ArchiveDivision.artifacts) {
      final pend = ref.watch(pendingArtifactsProvider);
      final pub = ref.watch(approvedArtifactsProvider);
      return (
        pend.whenData((list) => list.map(_CouncilItem.fromArtifact).toList()),
        pub.whenData((list) => list.map(_CouncilItem.fromArtifact).toList()),
      );
    }
    final pend = ref.watch(pendingLoreEntriesProvider(_division));
    final pub = ref.watch(liveApprovedLoreEntriesProvider(_division));
    return (
      pend.whenData((list) => list.map(_CouncilItem.fromLore).toList()),
      pub.whenData((list) => list.map(_CouncilItem.fromLore).toList()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final user = ref.watch(currentUserProvider).valueOrNull;
    final isAdmin = user?.role.isAdmin ?? false;
    final featured =
        ref.watch(loreConfigProvider).valueOrNull?.featuredChapters ??
        const <FeaturedChapterEntry>[];
    final (pendingAsync, publishedAsync) = _watchDivisionQueues();
    final pending = pendingAsync.hasError
        ? const <_CouncilItem>[]
        : (pendingAsync.valueOrNull ?? const <_CouncilItem>[]);
    final published = publishedAsync.hasError
        ? const <_CouncilItem>[]
        : (publishedAsync.valueOrNull ?? const <_CouncilItem>[]);
    final activeAsync = _tab == 0 ? pendingAsync : publishedAsync;
    if (!_autoFocusedPending &&
        !_userChangedDivision &&
        _tab == 0 &&
        pending.isEmpty &&
        !pendingAsync.isLoading) {
      ArchiveDivision? firstWithPending;
      for (final div in ArchiveDivision.values) {
        if (_divisionPendingCount(div) > 0) {
          firstWithPending = div;
          break;
        }
      }
      if (firstWithPending != null && firstWithPending != _division) {
        _autoFocusedPending = true;
        final targetDiv = firstWithPending;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_userChangedDivision) {
            setState(() {
              _division = targetDiv;
              _selectedId = null;
            });
          }
        });
      }
    }
    final isArtifacts = _division == ArchiveDivision.artifacts;
    final numberFieldLabel = isArtifacts
        ? 'Official artifact number'
        : 'Official ${_division.label.toLowerCase()} number';

    return Scaffold(
      backgroundColor: p.background,
      body: CodexAmbientBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CodexIconPillButton(
                          label: '‹ Sanctum',
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'THE COUNCIL',
                                style: CodexTypography.screenTitle(
                                  p.textPrimary,
                                ).copyWith(letterSpacing: 1.4),
                              ),
                              Text(
                                'Review & canonize Clairvoyance submissions',
                                style: CodexTypography.metadata(p.textMuted),
                              ),
                            ],
                          ),
                        ),
                        CodexIconPillButton(
                          label: '↻ Refresh',
                          onTap: _invalidateAllQueues,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final div in ArchiveDivision.values) ...[
                            Builder(
                              builder: (_) {
                                final count = _divisionPendingCount(div);
                                final suffix = count > 0 ? ' ($count)' : '';
                                return CodexChip(
                                  label: '${div.glyph} ${div.label}$suffix',
                                  selected: _division == div,
                                  dotColor: div.accentColor,
                                  onTap: () => _switchDivision(div),
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _CouncilTab(
                            label: 'Pending (${pending.length})',
                            active: _tab == 0,
                            onTap: () => _switchTab(0),
                          ),
                          const SizedBox(width: 8),
                          _CouncilTab(
                            label: 'Published (${published.length})',
                            active: _tab == 1,
                            onTap: () => _switchTab(1),
                          ),
                          if (isAdmin) ...[
                            const SizedBox(width: 8),
                            _CouncilTab(
                              label: 'Featured (${featured.length})',
                              active: _tab == 2,
                              onTap: () => _switchTab(2),
                            ),
                            const SizedBox(width: 8),
                            _CouncilTab(
                              label: 'Members',
                              active: _tab == 3,
                              onTap: () => _switchTab(3),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: _tab == 2 && isAdmin
                          ? _FeaturedChaptersManager(
                              featured: featured,
                              busy: _busy,
                              onMoveUp: (i) => _moveFeatured(featured, i, -1),
                              onMoveDown: (i) => _moveFeatured(featured, i, 1),
                              onRemove: (entry) => _runModerationAction(
                                () => ref
                                    .read(firestoreServiceProvider)
                                    .removeFeaturedChapter(
                                      entry.division,
                                      entry.entryId,
                                    ),
                                successToast: 'Removed from Featured Chapters',
                              ),
                            )
                          : _tab == 3 && isAdmin
                          ? _MembersHierarchyManager(
                              actor: user!,
                              usersAsync: ref.watch(allUsersProvider),
                              busy: _busy,
                              onUpdateMember:
                                  ({
                                    required target,
                                    required nextRole,
                                    required assignedLevel,
                                  }) => _runModerationAction(
                                    () => ref
                                        .read(firestoreServiceProvider)
                                        .updateUserHierarchy(
                                          actor: user,
                                          target: target,
                                          nextRole: nextRole,
                                          assignedLevel: assignedLevel,
                                        ),
                                    successToast:
                                        'Updated ${target.displayName} · ${AppUser.titleFor(role: nextRole, level: assignedLevel ?? 1)}',
                                  ),
                            )
                          : switch (activeAsync) {
                        AsyncError(:final error) => Center(
                          child: CodexSectionCard(
                            borderColor: p.danger.withValues(alpha: 0.6),
                            glowColor: p.danger,
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Unable to load Council queue: $error',
                                  textAlign: TextAlign.center,
                                  style: CodexTypography.body(p.danger),
                                ),
                                if (error.toString().contains(
                                  'permission-denied',
                                )) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Publish firebase/firestore.rules in Firebase Console → Firestore Database → Rules, and ensure users/${user?.uid ?? '<uid>'}.role is "ADMIN" or "MODERATOR".',
                                    textAlign: TextAlign.center,
                                    style: CodexTypography.metadata(
                                      p.textMuted,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                CodexIconPillButton(
                                  label: 'Retry',
                                  onTap: _invalidateAllQueues,
                                ),
                              ],
                            ),
                          ),
                        ),
                        AsyncLoading() when activeAsync.valueOrNull == null =>
                          const Center(child: CircularProgressIndicator()),
                        _ => Builder(
                          builder: (context) {
                            final items = _tab == 0 ? pending : published;
                            if (items.isEmpty) {
                              final otherPending = _tab == 0
                                  ? [
                                      for (final div in ArchiveDivision.values)
                                        if (div != _division &&
                                            _divisionPendingCount(div) > 0)
                                          (
                                            div: div,
                                            count: _divisionPendingCount(div),
                                          ),
                                    ]
                                  : const <({ArchiveDivision div, int count})>[];
                              return Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _tab == 0
                                          ? 'No pending ${isArtifacts ? 'submissions' : '${_division.label.toLowerCase()} dossiers'}.'
                                          : 'No published ${isArtifacts ? 'artifacts' : _division.pluralNoun.toLowerCase()}.',
                                      style: CodexTypography.body(p.textMuted),
                                    ),
                                    if (otherPending.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      Text(
                                        'Pending submissions in other divisions:',
                                        style: CodexTypography.metadata(
                                          p.textMuted,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        alignment: WrapAlignment.center,
                                        children: [
                                          for (final entry in otherPending)
                                            CodexChip(
                                              label:
                                                  '${entry.div.glyph} ${entry.div.label} (${entry.count})',
                                              selected: false,
                                              dotColor: entry.div.accentColor,
                                              onTap: () =>
                                                  _switchDivision(entry.div),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }
                            final filtered = _filterQueueItems(items);
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _CouncilSearchField(
                                  controller: _queueSearchCtrl,
                                  query: _queueQuery,
                                  hintText: _tab == 0
                                      ? 'Search pending ${_division.label.toLowerCase()} by title, class, or origin...'
                                      : 'Search published ${_division.label.toLowerCase()} by title, code, class, or origin...',
                                  onChanged: (v) =>
                                      setState(() => _queueQuery = v),
                                  onClear: () {
                                    _queueSearchCtrl.clear();
                                    setState(() => _queueQuery = '');
                                  },
                                ),
                                const SizedBox(height: 10),
                                Expanded(
                                  child: filtered.isEmpty
                                      ? Center(
                                          child: Text(
                                            'No matching ${_tab == 0 ? 'pending' : 'published'} entries found.',
                                            style: CodexTypography.body(
                                              p.textMuted,
                                            ),
                                          ),
                                        )
                                      : ListView.separated(
                                          padding: const EdgeInsets.only(
                                            bottom: 24,
                                          ),
                                          itemCount: filtered.length,
                                          separatorBuilder: (_, _) =>
                                              const SizedBox(height: 10),
                                          itemBuilder: (ctx, i) {
                                            final item = filtered[i];
                                final selected = _selectedId == item.id;
                                final isItemFeatured = featured.any(
                                  (f) =>
                                      f.division == item.division &&
                                      f.entryId == item.id,
                                );
                                return InkWell(
                                  onTap: () => _openPreview(item),
                                  borderRadius: BorderRadius.circular(8),
                                  child: CodexSectionCard(
                                    padding: const EdgeInsets.all(13),
                                    glowColor: item.glowColor,
                                    borderColor: selected ? p.accent : p.border,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.title,
                                                    style:
                                                        CodexTypography.button(
                                                          p.textPrimary,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    _tab == 0
                                                        ? item.subtitlePending
                                                        : item.subtitlePublished,
                                                    style:
                                                        CodexTypography.metadata(
                                                          p.textMuted,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (_tab == 0)
                                              CodexIconPillButton(
                                                label: selected
                                                    ? 'Hide'
                                                    : 'Review',
                                                active: selected,
                                                onTap: () => _selectItem(
                                                  item,
                                                  published,
                                                ),
                                              )
                                            else
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (isAdmin) ...[
                                                    IconButton(
                                                      tooltip: isItemFeatured
                                                          ? 'Remove from Featured Chapters'
                                                          : 'Feature on Landing',
                                                      visualDensity:
                                                          VisualDensity.compact,
                                                      constraints:
                                                          const BoxConstraints(
                                                            minWidth: 32,
                                                            minHeight: 32,
                                                          ),
                                                      padding: EdgeInsets.zero,
                                                      onPressed: _busy
                                                          ? null
                                                          : () =>
                                                                _toggleFeatured(
                                                                  item,
                                                                  featured,
                                                                ),
                                                      icon: Icon(
                                                        isItemFeatured
                                                            ? Icons.star_rounded
                                                            : Icons
                                                                  .star_border_rounded,
                                                        size: 20,
                                                        color: isItemFeatured
                                                            ? p.accent
                                                            : p.textMuted,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                  ] else if (isItemFeatured) ...[
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 7,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: p.accent
                                                            .withValues(
                                                              alpha: 0.14,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              999,
                                                            ),
                                                        border: Border.all(
                                                          color: p.accent
                                                              .withValues(
                                                                alpha: 0.55,
                                                              ),
                                                        ),
                                                      ),
                                                      child: Text(
                                                        '★ Featured',
                                                        style:
                                                            CodexTypography.badge(
                                                              p.accent,
                                                            ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                  ],
                                                  Text(
                                                    'Read ›',
                                                    style: CodexTypography.chip(
                                                      p.accent,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  CodexIconPillButton(
                                                    label: selected
                                                        ? 'Hide'
                                                        : 'Retract',
                                                    active: selected,
                                                    onTap: () => _selectItem(
                                                      item,
                                                      published,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                          ],
                                        ),
                                        if (selected && _tab == 0) ...[
                                          const SizedBox(height: 12),
                                          _ReviewPreviewSection(item: item),
                                          const SizedBox(height: 12),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  numberFieldLabel,
                                                  style: CodexTypography.chip(
                                                    p.textMuted,
                                                  ),
                                                ),
                                              ),
                                              CodexIconPillButton(
                                                label: _importantLore
                                                    ? 'Important Lore [0000] ✓'
                                                    : 'Reserve 0000 (Lore)',
                                                active: _importantLore,
                                                onTap: () {
                                                  if (!_busy) {
                                                    _toggleImportantLore(
                                                      published,
                                                    );
                                                  }
                                                },
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          TextField(
                                            controller: _numberCtrl,
                                            readOnly: _importantLore,
                                            keyboardType: TextInputType.number,
                                            maxLength: 4,
                                            style: CodexTypography.body(
                                              p.textPrimary,
                                            ),
                                            decoration: InputDecoration(
                                              counterText: '',
                                              prefixText:
                                                  _division.codePrefix != null
                                                      ? '${_division.codePrefix}-'
                                                      : null,
                                              prefixStyle: CodexTypography.body(
                                                p.accent,
                                              ),
                                              hintText: 'e.g. 0001',
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            _importantLore
                                                ? 'Reserved slot [${_division.formatNumberCode(0)}] for key lore entries.'
                                                : 'Auto-increments from ${_division.formatNumberCode(1)} · ${_division.formatNumberCode(0)} reserved for important lore.',
                                            style: CodexTypography.metadata(
                                              p.textMuted,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Canon',
                                                style: CodexTypography.body(
                                                  p.textPrimary,
                                                ),
                                              ),
                                              Switch.adaptive(
                                                value: _canon,
                                                activeThumbColor: p.accent,
                                                onChanged: (v) =>
                                                    setState(() => _canon = v),
                                              ),
                                            ],
                                          ),
                                          if (_actionError != null) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              _actionError!,
                                              style: CodexTypography.metadata(
                                                p.danger,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: CodexButton(
                                                  label: 'Reject',
                                                  filled: false,
                                                  dangerOutline: true,
                                                  onTap: _busy
                                                      ? null
                                                      : () => _reject(item),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: CodexButton(
                                                  label: _busy
                                                      ? 'Committing...'
                                                      : 'Approve',
                                                  onTap: _busy
                                                      ? null
                                                      : () => _approve(
                                                            item,
                                                            published,
                                                          ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ] else if (selected && _tab == 1) ...[
                                          const SizedBox(height: 12),
                                          Text(
                                            'Retracting removes this log from the public Archive and shifts later numbered logs up to fill its slot.',
                                            style: CodexTypography.metadata(
                                              p.textMuted,
                                            ),
                                          ),
                                          if (_actionError != null) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              _actionError!,
                                              style: CodexTypography.metadata(
                                                p.danger,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 10),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: CodexButton(
                                                  label: 'Reject',
                                                  filled: false,
                                                  dangerOutline: true,
                                                  onTap: _busy
                                                      ? null
                                                      : () => _reject(
                                                            item,
                                                            fromPublished: true,
                                                          ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: CodexButton(
                                                  label: _busy
                                                      ? 'Retracting...'
                                                      : 'Return to Pending',
                                                  filled: false,
                                                  onTap: _busy
                                                      ? null
                                                      : () => _retract(item),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (isAdmin) ...[
                                            const SizedBox(height: 8),
                                            CodexButton(
                                              label: isItemFeatured
                                                  ? '★ Remove from Featured Chapters'
                                                  : '★ Feature on Landing',
                                              filled: isItemFeatured,
                                              onTap: _busy
                                                  ? null
                                                  : () => _toggleFeatured(
                                                      item,
                                                      featured,
                                                    ),
                                            ),
                                            const SizedBox(height: 8),
                                            CodexButton(
                                              label: 'Delete permanently',
                                              filled: false,
                                              dangerOutline: true,
                                              onTap: _busy
                                                  ? null
                                                  : () => _confirmDelete(item),
                                            ),
                                          ],
                                        ],
                                      ],
                                    ),
                                  ),
                                );
                                          },
                                        ),
                                ),
                              ],
                            );
                          },
                        ),
                      },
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

class _CouncilItem {
  const _CouncilItem._({
    required this.id,
    required this.division,
    required this.title,
    required this.subtitlePending,
    required this.subtitlePublished,
    required this.glowColor,
    required this.assignedNumber,
    required this.isOfficialCanon,
    required this.hasPendingRevision,
    required this.summaryText,
    required this.bodyText,
    required this.memorandums,
    required this.stagedImageBase64,
    this.artifact,
    this.loreEntry,
  });

  factory _CouncilItem.fromArtifact(Artifact a) {
    final p = a.withPendingRevision();
    final cleanOrigin = CodexMarkup.stripTags(
      p.historicalOrigin,
      maskClassified: true,
    ).trim();
    final pubOrigin = CodexMarkup.stripTags(
      a.historicalOrigin,
      maskClassified: true,
    ).trim();
    return _CouncilItem._(
      id: a.id,
      division: ArchiveDivision.artifacts,
      title: p.title,
      subtitlePending: a.hasPendingRevision
          ? 'Revision · [${a.numberCode}] · ${p.anomalyClassDisplay} · $cleanOrigin'
          : '${p.anomalyClassDisplay} · $cleanOrigin',
      subtitlePublished:
          '${a.anomalyClassDisplay} · $pubOrigin · [${a.numberCode}]',
      glowColor: p.anomalyClassColor,
      assignedNumber: a.artifactNumber,
      isOfficialCanon: a.isOfficialCanon,
      hasPendingRevision: a.hasPendingRevision,
      summaryText: p.isSectionHidden(ArtifactSection.description)
          ? ''
          : CodexMarkup.stripTags(p.description, maskClassified: true).trim(),
      bodyText: CodexMarkup.stripTags(p.chapterContent, maskClassified: true),
      memorandums: p.memorandumsHidden ? const [] : p.memorandums,
      stagedImageBase64: p.stagedImageBase64,
      artifact: a,
    );
  }

  factory _CouncilItem.fromLore(LoreEntry e) {
    final p = e.withPendingRevision();
    final cleanPendingOrigin = CodexMarkup.stripTags(
      p.originOrDomain,
      maskClassified: true,
    ).trim();
    final cleanPubOrigin = CodexMarkup.stripTags(
      e.originOrDomain,
      maskClassified: true,
    ).trim();
    return _CouncilItem._(
      id: e.id,
      division: e.division,
      title: p.title,
      subtitlePending: e.hasPendingRevision
          ? 'Revision · [${e.entryCode}] · ${p.classification} · $cleanPendingOrigin'
          : '${p.classification} · $cleanPendingOrigin',
      subtitlePublished:
          '${e.classification} · $cleanPubOrigin · [${e.entryCode}]',
      glowColor: p.classificationColor,
      assignedNumber: e.resolvedNumber,
      isOfficialCanon: e.isOfficialCanon,
      hasPendingRevision: e.hasPendingRevision,
      summaryText: CodexMarkup.stripTags(
        p.summary,
        maskClassified: true,
      ).trim(),
      bodyText: CodexMarkup.stripTags(p.dossierContent, maskClassified: true),
      memorandums: p.memorandumsHidden ? const [] : p.memorandums,
      stagedImageBase64: null,
      loreEntry: e,
    );
  }

  final String id;
  final ArchiveDivision division;
  final String title;
  final String subtitlePending;
  final String subtitlePublished;
  final Color glowColor;
  final int? assignedNumber;
  final bool isOfficialCanon;
  final bool hasPendingRevision;
  final String summaryText;
  final String bodyText;
  final List<String> memorandums;
  final String? stagedImageBase64;
  final Artifact? artifact;
  final LoreEntry? loreEntry;

  FeaturedChapterEntry? toFeaturedEntry() {
    if (artifact != null) return FeaturedChapterEntry.fromArtifact(artifact!);
    if (loreEntry != null) return FeaturedChapterEntry.fromLoreEntry(loreEntry!);
    return null;
  }
}

class _CouncilSearchField extends StatelessWidget {
  const _CouncilSearchField({
    required this.controller,
    required this.query,
    required this.hintText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String query;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: CodexTypography.body(p.textPrimary),
      decoration: InputDecoration(
        isDense: true,
        hintText: hintText,
        prefixIcon: Icon(Icons.search, size: 18, color: p.textMuted),
        suffixIcon: query.isEmpty
            ? null
            : IconButton(
                icon: Icon(Icons.close, size: 16, color: p.textMuted),
                onPressed: onClear,
              ),
      ),
    );
  }
}

class _FeaturedChaptersManager extends StatefulWidget {
  const _FeaturedChaptersManager({
    required this.featured,
    required this.busy,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onRemove,
  });

  final List<FeaturedChapterEntry> featured;
  final bool busy;
  final ValueChanged<int> onMoveUp;
  final ValueChanged<int> onMoveDown;
  final ValueChanged<FeaturedChapterEntry> onRemove;

  @override
  State<_FeaturedChaptersManager> createState() =>
      _FeaturedChaptersManagerState();
}

class _FeaturedChaptersManagerState extends State<_FeaturedChaptersManager> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<({int index, FeaturedChapterEntry entry})> _filterFeatured(
    List<FeaturedChapterEntry> featured,
  ) {
    final q = _query.trim().toLowerCase();
    final indexed = <({int index, FeaturedChapterEntry entry})>[];
    for (var i = 0; i < featured.length; i++) {
      final entry = featured[i];
      if (q.isEmpty ||
          entry.title.toLowerCase().contains(q) ||
          entry.chapterLabel.toLowerCase().contains(q) ||
          entry.synopsis.toLowerCase().contains(q) ||
          entry.originTag.toLowerCase().contains(q) ||
          entry.division.label.toLowerCase().contains(q)) {
        indexed.add((index: i, entry: entry));
      }
    }
    return indexed;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final featured = widget.featured;
    final busy = widget.busy;
    if (featured.isEmpty) {
      return Center(
        child: Text(
          'No featured chapters configured.\nOpen Published under any division and tap the ☆ star icon on a log.',
          textAlign: TextAlign.center,
          style: CodexTypography.body(p.textMuted),
        ),
      );
    }

    final filtered = _filterFeatured(featured);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CouncilSearchField(
          controller: _searchCtrl,
          query: _query,
          hintText:
              'Search featured chapters by title, code, division, or origin...',
          onChanged: (v) => setState(() => _query = v),
          onClear: () {
            _searchCtrl.clear();
            setState(() => _query = '');
          },
        ),
        const SizedBox(height: 10),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'No matching featured chapters found.',
                    style: CodexTypography.body(p.textMuted),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: filtered.length,
                  itemBuilder: (_, idx) {
                    final origIndex = filtered[idx].index;
                    final item = filtered[idx].entry;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: CodexSectionCard(
                        padding: const EdgeInsets.all(14),
                        glowColor: item.accentColor,
                        borderColor: item.accentColor.withValues(alpha: 0.45),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.chapterLabel,
                                        style: CodexTypography.badge(p.accent),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.title,
                                        style: CodexTypography.button(
                                          p.textPrimary,
                                        ),
                                      ),
                                      if (item.originTag.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          '${item.division.label} · ${item.originTag}',
                                          style: CodexTypography.metadata(
                                            p.textMuted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Move up',
                                  onPressed: busy || origIndex == 0
                                      ? null
                                      : () => widget.onMoveUp(origIndex),
                                  icon: const Icon(
                                    Icons.arrow_upward,
                                    size: 18,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Move down',
                                  onPressed:
                                      busy || origIndex == featured.length - 1
                                      ? null
                                      : () => widget.onMoveDown(origIndex),
                                  icon: const Icon(
                                    Icons.arrow_downward,
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            CodexButton(
                              label: 'Remove from Featured',
                              filled: false,
                              dangerOutline: true,
                              onTap: busy ? null : () => widget.onRemove(item),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _MembersHierarchyManager extends StatefulWidget {
  const _MembersHierarchyManager({
    required this.actor,
    required this.usersAsync,
    required this.busy,
    required this.onUpdateMember,
  });

  final AppUser actor;
  final AsyncValue<List<AppUser>> usersAsync;
  final bool busy;
  final Future<void> Function({
    required AppUser target,
    required UserRole nextRole,
    required int? assignedLevel,
  })
  onUpdateMember;

  @override
  State<_MembersHierarchyManager> createState() =>
      _MembersHierarchyManagerState();
}

class _MembersHierarchyManagerState extends State<_MembersHierarchyManager> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<AppUser> _filterMembers(List<AppUser> users) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return users;
    return users.where((member) {
      final levelTag = 'level ${member.hierarchyLevel}';
      final lvTag = 'lv ${member.hierarchyLevel}';
      return member.displayName.toLowerCase().contains(q) ||
          member.email.toLowerCase().contains(q) ||
          member.rankTitle.toLowerCase().contains(q) ||
          levelTag.contains(q) ||
          lvTag.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final actor = widget.actor;
    final usersAsync = widget.usersAsync;
    final busy = widget.busy;
    final onUpdateMember = widget.onUpdateMember;
    return switch (usersAsync) {
      AsyncError(:final error) => Center(
        child: Text(
          'Unable to load members: $error',
          style: CodexTypography.body(p.danger),
        ),
      ),
      AsyncLoading() when usersAsync.valueOrNull == null => const Center(
        child: CircularProgressIndicator(),
      ),
      _ => Builder(
        builder: (context) {
          final users = usersAsync.valueOrNull ?? const <AppUser>[];
          if (users.isEmpty) {
            return Center(
              child: Text(
                'No Seekers registered yet.',
                style: CodexTypography.body(p.textMuted),
              ),
            );
          }

          final filtered = _filterMembers(users);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _CouncilSearchField(
                controller: _searchCtrl,
                query: _query,
                hintText:
                    'Search members by name, email, title, or level...',
                onChanged: (v) => setState(() => _query = v),
                onClear: () {
                  _searchCtrl.clear();
                  setState(() => _query = '');
                },
              ),
              const SizedBox(height: 10),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No matching members found.',
                          style: CodexTypography.body(p.textMuted),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: filtered.length + 1,
                        itemBuilder: (_, idx) {
                          if (idx == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                actor.role.isSuperAdmin
                                    ? 'Natural TP caps at Level 3. Super Admin can assign Level 4, Level 5, and promote members to Admin (The Overseer).'
                                    : 'Natural TP caps at Level 3. Admins may grant up to Level 4 or Inquisitor; Super Admin grants Level 5 or The Overseer title.',
                                style: CodexTypography.metadata(p.textMuted),
                              ),
                            );
                          }
                          final member = filtered[idx - 1];
              final canEdit =
                  member.uid != actor.uid &&
                  !member.role.isSuperAdmin &&
                  (actor.role.isSuperAdmin || member.role != UserRole.admin);
              final assignableRoles = <UserRole>[
                UserRole.reader,
                UserRole.author,
                UserRole.moderator,
                if (actor.role.isSuperAdmin) UserRole.admin,
              ];

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CodexSectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        member.displayName,
                        style: CodexTypography.button(p.textPrimary),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${member.rankTitle} · Level ${member.hierarchyLevel} · ✦ ${member.truthPoints} TP',
                        style: CodexTypography.metadata(p.accent),
                      ),
                      const SizedBox(height: 10),
                      if (!canEdit)
                        Text(
                          member.uid == actor.uid
                              ? 'Your current standing.'
                              : 'Protected Overseer standing — requires Super Admin.',
                          style: CodexTypography.metadata(p.textMuted),
                        )
                      else ...[
                        Text(
                          'Role & Title',
                          style: CodexTypography.badge(p.textMuted),
                        ),
                        const SizedBox(height: 6),
                        IgnorePointer(
                          ignoring: busy,
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final role in assignableRoles)
                                CodexChip(
                                  label: role == UserRole.admin
                                      ? 'Admin · The Overseer'
                                      : role.defaultInUniverseTitle,
                                  selected: member.role == role,
                                  onTap: () => onUpdateMember(
                                    target: member,
                                    nextRole: role,
                                    assignedLevel: member.assignedLevel,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Clearance Level Cap',
                          style: CodexTypography.badge(p.textMuted),
                        ),
                        const SizedBox(height: 6),
                        IgnorePointer(
                          ignoring: busy,
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              CodexChip(
                                label: 'Cap Lv 3 (Natural)',
                                selected: member.assignedLevel == null ||
                                    member.assignedLevel! <= 3,
                                onTap: () => onUpdateMember(
                                  target: member,
                                  nextRole: member.role,
                                  assignedLevel: null,
                                ),
                              ),
                              CodexChip(
                                label: 'Assign Level 4',
                                selected: member.assignedLevel == 4,
                                onTap: () => onUpdateMember(
                                  target: member,
                                  nextRole: member.role,
                                  assignedLevel: 4,
                                ),
                              ),
                              if (actor.role.isSuperAdmin)
                                CodexChip(
                                  label: 'Assign Level 5',
                                  selected: member.assignedLevel == 5,
                                  onTap: () => onUpdateMember(
                                    target: member,
                                    nextRole: member.role,
                                    assignedLevel: 5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    };
  }
}

class _ReviewPreviewSection extends StatelessWidget {
  const _ReviewPreviewSection({required this.item});

  final _CouncilItem item;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final hasImageSlot = item.division == ArchiveDivision.artifacts;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (item.hasPendingRevision && item.assignedNumber != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: p.pillSurface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: p.accent),
                  ),
                  child: Text(
                    'Revision pending for [${item.division.formatNumberCode(item.assignedNumber!)}]',
                    style: CodexTypography.badge(p.accent),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (item.summaryText.isNotEmpty) ...[
                Text(
                  item.division == ArchiveDivision.artifacts
                      ? 'Description'
                      : 'Summary',
                  style: CodexTypography.chip(p.textMuted),
                ),
                const SizedBox(height: 4),
                Text(
                  item.summaryText,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: CodexTypography.body(p.textMuted),
                ),
                const SizedBox(height: 8),
              ],
              Text('Text', style: CodexTypography.chip(p.textMuted)),
              const SizedBox(height: 4),
              Text(
                item.bodyText,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: CodexTypography.body(p.textPrimary),
              ),
              if (item.memorandums.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Memorandums (${item.memorandums.length})',
                  style: CodexTypography.chip(p.accent),
                ),
                const SizedBox(height: 4),
                Text(
                  CodexMarkup.stripTags(
                    item.memorandums.last,
                    maskClassified: true,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CodexTypography.metadata(p.textMuted),
                ),
              ],
            ],
          ),
        ),
        if (hasImageSlot) ...[
          const SizedBox(width: 10),
          SizedBox(
            width: 100,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Staged image', style: CodexTypography.chip(p.textMuted)),
                const SizedBox(height: 4),
                if (item.stagedImageBase64 != null &&
                    item.stagedImageBase64!.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      height: 76,
                      width: 100,
                      color: p.surface,
                      child: Image.memory(
                        base64Decode(item.stagedImageBase64!),
                        fit: BoxFit.contain,
                      ),
                    ),
                  )
                else
                  const CorruptedVisionFallback(height: 76),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CouncilTab extends StatelessWidget {
  const _CouncilTab({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? p.pillSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? p.accent : p.border),
        ),
        child: Text(
          label,
          style: CodexTypography.dossierLabel(
            active ? p.accent : p.textMuted,
            active: active,
          ),
        ),
      ),
    );
  }
}
