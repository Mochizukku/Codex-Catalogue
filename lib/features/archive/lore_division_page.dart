import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../models/lore_entry.dart';
import '../../providers/codex_providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_reading_portal.dart';
import '../../widgets/codex_rich_text.dart';
import '../auth/auth_screen.dart';
import 'lore_entry_detail_screen.dart';

class LoreDivisionPage extends ConsumerStatefulWidget {
  const LoreDivisionPage({super.key, required this.division});

  final ArchiveDivision division;

  @override
  ConsumerState<LoreDivisionPage> createState() => _LoreDivisionPageState();
}

class _LoreDivisionPageState extends ConsumerState<LoreDivisionPage>
    with AutomaticKeepAliveClientMixin {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String? _selectedClassification;

  List<LoreEntry>? _lastSource;
  String? _lastQuery;
  String? _lastClass;
  List<LoreEntry> _cachedFiltered = const [];
  List<LoreEntry>? _lastClassSource;
  List<String> _cachedClassifications = const [];

  @override
  bool get wantKeepAlive => true;

  @override
  void didUpdateWidget(covariant LoreDivisionPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.division != widget.division) {
      _searchCtrl.clear();
      _query = '';
      _selectedClassification = null;
      _lastSource = null;
      _lastClassSource = null;
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openEntry(BuildContext context, LoreEntry entry) {
    final user = ref.read(currentUserProvider).valueOrNull;
    final rootNav = Navigator.of(context, rootNavigator: true);
    if (user == null) {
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
        metadata: CodexReadingPortalMetadata.fromLoreEntry(entry),
        builder: (_) => LoreEntryDetailScreen(entry: entry),
      ),
    );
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
              claimKey: CodexTruthPoints.loreOpenClaim(
                entry.division,
                entry.id,
              ),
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

  List<String> _extractClassifications(List<LoreEntry> source) {
    if (identical(source, _lastClassSource)) return _cachedClassifications;
    final classifications = <String>[];
    for (final e in source) {
      if (!classifications.contains(e.classification)) {
        classifications.add(e.classification);
      }
    }
    _lastClassSource = source;
    _cachedClassifications = classifications;
    return classifications;
  }

  List<LoreEntry> _filterEntries(List<LoreEntry> source) {
    if (identical(source, _lastSource) &&
        _query == _lastQuery &&
        _selectedClassification == _lastClass) {
      return _cachedFiltered;
    }
    final q = _query.trim().toLowerCase();
    final filtered = source.where((entry) {
      final matchesClass =
          _selectedClassification == null ||
          entry.classification.toLowerCase() ==
              _selectedClassification!.toLowerCase();
      if (!matchesClass) return false;
      if (q.isEmpty) return true;
      return entry.title.toLowerCase().contains(q) ||
          entry.entryCode.toLowerCase().contains(q) ||
          entry.originOrDomain.toLowerCase().contains(q) ||
          entry.summary.toLowerCase().contains(q);
    }).toList();
    _lastSource = source;
    _lastQuery = _query;
    _lastClass = _selectedClassification;
    _cachedFiltered = filtered;
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.codex;
    final div = widget.division;
    final entriesAsync = ref.watch(loreDivisionEntriesProvider(div));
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
                      '${div.glyph}  ${div.label.toUpperCase()}',
                      style: CodexTypography.screenTitle(
                        p.textPrimary,
                      ).copyWith(letterSpacing: 1.4),
                    ),
                    Text(
                      div.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _query = v),
            style: CodexTypography.body(p.textPrimary),
            decoration: InputDecoration(
              hintText:
                  'Search ${div.label.toLowerCase()} by title, code, or domain...',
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
          switch (entriesAsync) {
            AsyncData(:final value) => Expanded(
              child: Builder(
                builder: (context) {
                  final classifications = _extractClassifications(value);
                  final items = _filterEntries(value);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (classifications.isNotEmpty) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              CodexChip(
                                label: 'All',
                                selected: _selectedClassification == null,
                                onTap: () => setState(
                                  () => _selectedClassification = null,
                                ),
                              ),
                              const SizedBox(width: 6),
                              for (final c in classifications) ...[
                                CodexChip(
                                  label: c,
                                  selected: _selectedClassification == c,
                                  dotColor: value
                                      .firstWhere((e) => e.classification == c)
                                      .classificationColor,
                                  onTap: () => setState(
                                    () => _selectedClassification =
                                        _selectedClassification == c ? null : c,
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Expanded(
                        child: items.isEmpty
                            ? Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 420,
                                  ),
                                  child: CodexSectionCard(
                                    padding: const EdgeInsets.all(22),
                                    child: Text(
                                      value.isEmpty
                                          ? 'No ${div.pluralNoun.toLowerCase()} have been archived yet.'
                                          : 'No ${div.pluralNoun.toLowerCase()} match the current filters.',
                                      textAlign: TextAlign.center,
                                      style: CodexTypography.body(p.textMuted),
                                    ),
                                  ),
                                ),
                              )
                            : LayoutBuilder(
                                builder: (ctx, box) {
                                  if (box.maxWidth >= 640) {
                                    return GridView.builder(
                                      padding: const EdgeInsets.only(
                                        bottom: 24,
                                      ),
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: 2,
                                            mainAxisSpacing: 12,
                                            crossAxisSpacing: 12,
                                            mainAxisExtent: 204,
                                          ),
                                      itemCount: items.length,
                                      itemBuilder: (_, i) => _LoreEntryCard(
                                        entry: items[i],
                                        onTap: () => _openEntry(ctx, items[i]),
                                      ),
                                    );
                                  }

                                  return ListView.separated(
                                    padding: const EdgeInsets.only(bottom: 20),
                                    itemCount: items.length,
                                    separatorBuilder: (_, _) =>
                                        const SizedBox(height: 10),
                                    itemBuilder: (_, i) => _LoreEntryCard(
                                      entry: items[i],
                                      onTap: () => _openEntry(ctx, items[i]),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
            AsyncError(:final error) => Expanded(
              child: Center(
                child: CodexSectionCard(
                  borderColor: p.danger.withValues(alpha: 0.6),
                  glowColor: p.danger,
                  child: Text(
                    'Unable to load ${div.label} archive: $error',
                    textAlign: TextAlign.center,
                    style: CodexTypography.body(p.danger),
                  ),
                ),
              ),
            ),
            _ => const Expanded(
              child: Center(child: CircularProgressIndicator()),
            ),
          },
        ],
      ),
    );
  }
}

class _LoreEntryCard extends StatefulWidget {
  const _LoreEntryCard({required this.entry, required this.onTap});

  final LoreEntry entry;
  final VoidCallback onTap;

  @override
  State<_LoreEntryCard> createState() => _LoreEntryCardState();
}

class _LoreEntryCardState extends State<_LoreEntryCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final entry = widget.entry;
    final isDark = p.mode == CodexThemeMode.dark;
    final classColor = entry.classificationColor;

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
                              entry.entryCode,
                              style: CodexTypography.artifactId(p.accent),
                            ),
                          ),
                          Container(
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
                              entry.classification,
                              style: CodexTypography.badge(classColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        entry.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: CodexTypography.cardTitle(p.textPrimary),
                      ),
                      const SizedBox(height: 5),
                      CodexRichText(
                        content: entry.summary,
                        baseFontSize: 13,
                        baseColorOverride: p.textMuted,
                        maxLines: 2,
                        maxScaleFactor: 1.18,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: CodexRichText(
                              content: entry.originOrDomain,
                              baseFontSize: 11.5,
                              baseColorOverride: p.textMuted,
                              maxLines: 1,
                              maxScaleFactor: 1.12,
                            ),
                          ),
                          if (entry.isOfficialCanon) ...[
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
