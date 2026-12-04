import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../models/artifact.dart';
import '../../providers/codex_providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_reading_portal.dart';
import '../../widgets/codex_tutorial_dialog.dart';
import '../auth/auth_screen.dart';
import '../reader/reader_screen.dart';

enum _ArchiveSort {
  number('Artifact #'),
  rating('Top Rated'),
  newest('Newest');

  const _ArchiveSort(this.label);
  final String label;
}

class ArtifactsArchivePage extends ConsumerStatefulWidget {
  const ArtifactsArchivePage({super.key});

  @override
  ConsumerState<ArtifactsArchivePage> createState() =>
      _ArtifactsArchivePageState();
}

class _ArtifactsArchivePageState extends ConsumerState<ArtifactsArchivePage>
    with AutomaticKeepAliveClientMixin {
  final _searchCtrl = TextEditingController();
  String _query = '';
  _ArchiveSort _sort = _ArchiveSort.number;
  late final CodexTourController _tour;
  Artifact? _firstVisibleArtifact;

  List<Artifact>? _lastSource;
  String? _lastQuery;
  _ArchiveSort? _lastSort;
  List<Artifact> _cachedFiltered = const [];

  List<String>? _lastConfigEras;
  List<Artifact>? _lastAllArtifacts;
  List<String> _cachedEras = const [];
  List<String>? _lastConfigClasses;
  List<Artifact>? _lastClassArtifacts;
  List<String> _cachedCustomClasses = const [];

  @override
  bool get wantKeepAlive => true;

  bool _openFirstArtifactForTour() {
    final first = _firstVisibleArtifact;
    final user = ref.read(currentUserProvider).valueOrNull;
    if (!mounted || first == null || user == null) return false;
    _openArtifact(context, first, fromTourButton: true);
    return true;
  }

  @override
  void initState() {
    super.initState();
    _tour = ref.read(codexTourProvider);
    _tour.onOpenFirstArtifact = _openFirstArtifactForTour;
  }

  @override
  void dispose() {
    if (_tour.onOpenFirstArtifact == _openFirstArtifactForTour) {
      _tour.onOpenFirstArtifact = null;
    }
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openArtifact(
    BuildContext context,
    Artifact artifact, {
    bool fromTourButton = false,
  }) {
    final user = ref.read(currentUserProvider).valueOrNull;
    final rootNav = Navigator.of(context, rootNavigator: true);
    if (user == null) {
      if (_tour.isWaitingFor(CodexTourAction.openedStory)) {
        _tour.dismissTour();
      }
      showTruthGateDialog(
        context,
        onSignUp: () => rootNav.push(
          buildCodexSlideRoute(const AuthScreen(initialSignUp: true)),
        ),
        onSignIn: () => rootNav.push(
          buildCodexSlideRoute(const AuthScreen(initialSignUp: false)),
        ),
      );
      return;
    }

    rootNav.push(
      buildCodexReadingRoute(
        metadata: CodexReadingPortalMetadata.fromArtifact(artifact),
        builder: (_) => ReaderScreen(artifact: artifact),
      ),
    );
    if (!fromTourButton) {
      _tour.notifyAction(CodexTourAction.openedStory);
    }
    if (ref.read(firebaseReadyProvider)) {
      final fs = ref.read(firestoreServiceProvider);
      final targetUid = user.uid;
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 900), () async {
          if (!mounted) return;
          final activeUser = ref.read(currentUserProvider).valueOrNull;
          if (activeUser != null && activeUser.uid != targetUid) return;
          try {
            final awarded = await fs.awardTruthPointsOnce(
              userId: targetUid,
              claimKey: CodexTruthPoints.artifactOpenClaim(artifact.id),
              points: CodexTruthPoints.storyOpen,
            );
            if (awarded > 0 && context.mounted) {
              showCodexToast(
                context,
                '✦ +$awarded Truth Points · Log opened',
              );
            }
          } catch (e) {
            debugPrint('TP open claim failed: $e');
            if (context.mounted) {
              showCodexToast(context, AuthService.formatAuthError(e));
            }
          }
        }),
      );
    }
  }

  List<Artifact> _applySearchAndSort(List<Artifact> source) {
    if (identical(source, _lastSource) &&
        _query == _lastQuery &&
        _sort == _lastSort) {
      return _cachedFiltered;
    }
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<Artifact>.from(source)
        : source.where((a) {
            return a.title.toLowerCase().contains(q) ||
                a.bracketedCode.toLowerCase().contains(q) ||
                a.numberCode.contains(q) ||
                a.anomalyClassDisplay.toLowerCase().contains(q) ||
                a.historicalOrigin.toLowerCase().contains(q);
          }).toList();

    switch (_sort) {
      case _ArchiveSort.number:
        filtered.sort(
          (a, b) =>
              (a.artifactNumber ?? 9999).compareTo(b.artifactNumber ?? 9999),
        );
      case _ArchiveSort.rating:
        filtered.sort((a, b) => b.rating.compareTo(a.rating));
      case _ArchiveSort.newest:
        filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    }
    _lastSource = source;
    _lastQuery = _query;
    _lastSort = _sort;
    _cachedFiltered = filtered;
    return filtered;
  }

  List<String> _buildDynamicEras(List<String> configEras, List<Artifact> arts) {
    if (identical(configEras, _lastConfigEras) &&
        identical(arts, _lastAllArtifacts)) {
      return _cachedEras;
    }
    final seen = <String>{};
    final result = <String>[];

    void addEra(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;
      if (seen.add(trimmed.toLowerCase())) result.add(trimmed);
    }

    for (final era in configEras) {
      addEra(era);
    }
    final customEras = <String>[];
    for (final art in arts) {
      final origin = art.historicalOrigin.trim();
      if (origin.isNotEmpty && !seen.contains(origin.toLowerCase())) {
        customEras.add(origin);
      }
    }
    customEras.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    for (final era in customEras) {
      addEra(era);
    }
    _lastConfigEras = configEras;
    _lastAllArtifacts = arts;
    _cachedEras = result;
    return result;
  }

  List<String> _buildDynamicCustomClasses(
    List<String> configClasses,
    List<Artifact> arts,
  ) {
    if (identical(configClasses, _lastConfigClasses) &&
        identical(arts, _lastClassArtifacts)) {
      return _cachedCustomClasses;
    }
    final baseLabels = {
      for (final c in AnomalyClass.values) c.label.toLowerCase(),
    };
    final seen = <String>{...baseLabels};
    final result = <String>[];

    void addClass(String raw) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return;
      if (seen.add(trimmed.toLowerCase())) result.add(trimmed);
    }

    for (final cls in configClasses) {
      addClass(cls);
    }
    final discovered = <String>[];
    for (final art in arts) {
      final label = art.anomalyClassDisplay.trim();
      if (label.isNotEmpty && !seen.contains(label.toLowerCase())) {
        discovered.add(label);
      }
    }
    discovered.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    for (final cls in discovered) {
      addClass(cls);
    }
    _lastConfigClasses = configClasses;
    _lastClassArtifacts = arts;
    _cachedCustomClasses = result;
    return result;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.codex;
    final selectedClass = ref.watch(selectedAnomalyClassProvider);
    final selectedEra = ref.watch(selectedEraProvider);
    final config = ref.watch(loreConfigProvider).valueOrNull;
    final configEras =
        config?.historicalOrigins ??
        const ['Ancient Egypt', 'Rome', 'Athens', 'Multiverse'];
    final configClasses = config?.anomalyClasses ?? const <String>[];
    final allArtifacts =
        ref.watch(approvedArtifactsProvider).valueOrNull ?? const <Artifact>[];
    final loreConfig = _buildDynamicEras(configEras, allArtifacts);
    final customClasses = _buildDynamicCustomClasses(configClasses, allArtifacts);
    final artifactsAsync = ref.watch(filteredArtifactsProvider);
    final user = ref.watch(currentUserProvider).valueOrNull;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CodexIconPillButton(
                label: '‹ Archive',
                onTap: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ARTIFACTS',
                      style: CodexTypography.screenTitle(
                        p.textPrimary,
                      ).copyWith(letterSpacing: 1.5),
                    ),
                    Text(
                      'Catalogued anomalies & memory logs',
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ],
                ),
              ),
              if (user != null)
                CodexTruthPointsBadge(truthPoints: user.truthPoints),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            key: ref.read(codexTourProvider).artifactsSearchBarKey,
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            style: CodexTypography.body(p.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search by title, [0417], class, or origin...',
              prefixIcon: Icon(Icons.search, size: 18, color: p.textMuted),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      icon: Icon(Icons.close, size: 16, color: p.textMuted),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final s in _ArchiveSort.values)
                CodexIconPillButton(
                  label: s.label,
                  active: _sort == s,
                  onTap: () => setState(() => _sort = s),
                ),
              Container(
                width: 1,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                color: p.border,
              ),
              _ArchiveFilterDropdown(
                key: const ValueKey('archive_class_dropdown'),
                prefix: 'Class',
                allLabel: 'All classes',
                selectedValue: selectedClass,
                dotColor: selectedClass == null
                    ? null
                    : AnomalyClass.colorForLabel(selectedClass),
                options: [
                  for (final c in AnomalyClass.values)
                    (label: c.label, dotColor: c.color),
                  for (final cls in customClasses)
                    (label: cls, dotColor: AnomalyClass.colorForLabel(cls)),
                ],
                onSelected: (next) =>
                    ref.read(selectedAnomalyClassProvider.notifier).state = next,
              ),
              _ArchiveFilterDropdown(
                key: const ValueKey('archive_era_dropdown'),
                prefix: 'Era',
                allLabel: 'All eras',
                selectedValue: selectedEra,
                options: [
                  for (final era in loreConfig) (label: era, dotColor: null),
                ],
                onSelected: (next) =>
                    ref.read(selectedEraProvider.notifier).state = next,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: switch (artifactsAsync) {
              AsyncData(:final value) => Builder(
                builder: (context) {
                  final items = _applySearchAndSort(value);
                  _firstVisibleArtifact = items.isEmpty ? null : items.first;
                  if (items.isEmpty) {
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: CodexSectionCard(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.menu_book_outlined,
                                size: 32,
                                color: p.accent,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'No catalogued artifacts match the current filters.',
                                textAlign: TextAlign.center,
                                style: CodexTypography.body(p.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }

                  return LayoutBuilder(
                    builder: (ctx, box) {
                      if (box.maxWidth >= 640) {
                        return GridView.builder(
                          padding: const EdgeInsets.only(bottom: 24),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                mainAxisExtent: 178,
                              ),
                          itemCount: items.length,
                          itemBuilder: (_, i) => ArtifactCard(
                            key: i == 0 ? _tour.firstArtifactCardKey : null,
                            artifact: items[i],
                            onTap: () => _openArtifact(ctx, items[i]),
                          ),
                        );
                      }

                      return ListView.separated(
                        padding: const EdgeInsets.only(bottom: 20),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => ArtifactCard(
                          key: i == 0 ? _tour.firstArtifactCardKey : null,
                          artifact: items[i],
                          onTap: () => _openArtifact(ctx, items[i]),
                        ),
                      );
                    },
                  );
                },
              ),
              AsyncError(:final error) => Center(
                child: CodexSectionCard(
                  borderColor: p.danger.withValues(alpha: 0.6),
                  glowColor: p.danger,
                  child: Text(
                    'Unable to load Firestore archive: $error',
                    textAlign: TextAlign.center,
                    style: CodexTypography.body(p.danger),
                  ),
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

class _ArchiveFilterDropdown extends StatelessWidget {
  const _ArchiveFilterDropdown({
    super.key,
    required this.prefix,
    required this.allLabel,
    required this.selectedValue,
    required this.options,
    required this.onSelected,
    this.dotColor,
  });

  static const _allSentinel = '__codex_all__';

  final String prefix;
  final String allLabel;
  final String? selectedValue;
  final Color? dotColor;
  final List<({String label, Color? dotColor})> options;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final active = selectedValue != null;
    final fg = active ? p.onAccent : p.textPrimary;

    return PopupMenuButton<String>(
      tooltip: 'Filter by $prefix',
      initialValue: selectedValue ?? _allSentinel,
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.border),
      ),
      onSelected: (value) => onSelected(value == _allSentinel ? null : value),
      itemBuilder: (_) => [
        _buildMenuItem(
          context,
          value: _allSentinel,
          label: allLabel,
          isSelected: selectedValue == null,
        ),
        const PopupMenuDivider(height: 6),
        for (final opt in options)
          _buildMenuItem(
            context,
            value: opt.label,
            label: opt.label,
            dotColor: opt.dotColor,
            isSelected: selectedValue == opt.label,
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? p.accent : p.surface.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? p.accent : p.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? p.onAccent : dotColor,
                ),
              ),
              const SizedBox(width: 6),
            ],
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 165),
              child: Text(
                selectedValue == null ? '$prefix: All' : '$prefix: $selectedValue',
                overflow: TextOverflow.ellipsis,
                style: CodexTypography.chip(fg),
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: fg,
            ),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildMenuItem(
    BuildContext context, {
    required String value,
    required String label,
    required bool isSelected,
    Color? dotColor,
  }) {
    final p = context.codex;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          if (dotColor != null) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(shape: BoxShape.circle, color: dotColor),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: CodexTypography.body(
                isSelected ? p.accent : p.textPrimary,
              ).copyWith(
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          if (isSelected) ...[
            const SizedBox(width: 8),
            Icon(Icons.check_rounded, size: 16, color: p.accent),
          ],
        ],
      ),
    );
  }
}
