import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/theme/codex_theme.dart';
import '../../../core/theme/codex_tokens.dart';
import '../../../models/artifact.dart';
import '../../../models/lore_entry.dart';
import '../../../providers/codex_providers.dart';
import '../../../widgets/codex_ambient_shell.dart';
import '../../../widgets/codex_components.dart';

class CodexPickedLog {
  const CodexPickedLog({
    required this.division,
    required this.id,
    required this.code,
    required this.title,
  });

  final ArchiveDivision division;
  final String id;
  final String code;
  final String title;
}

Future<CodexPickedLog?> showCodexLogPickerSheet(
  BuildContext context, {
  ArchiveDivision initialDivision = ArchiveDivision.entities,
}) {
  return showModalBottomSheet<CodexPickedLog>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CodexLogPickerSheet(initialDivision: initialDivision),
  );
}

class _CodexLogPickerSheet extends ConsumerStatefulWidget {
  const _CodexLogPickerSheet({required this.initialDivision});

  final ArchiveDivision initialDivision;

  @override
  ConsumerState<_CodexLogPickerSheet> createState() =>
      _CodexLogPickerSheetState();
}

class _CodexLogPickerSheetState extends ConsumerState<_CodexLogPickerSheet> {
  late ArchiveDivision _division;
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _division = widget.initialDivision;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final items = _resolveItems();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 540),
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 24, 12, 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
              boxShadow: [
                BoxShadow(
                  color: AnomalyClass.cursed.color.withValues(alpha: 0.22),
                  blurRadius: 24,
                ),
              ],
            ),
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
                            'LINK CODEX LOG',
                            style: CodexTypography.dossierTitle(p.textPrimary),
                          ),
                          Text(
                            'Connect selected prose to an existing archive entry',
                            style: CodexTypography.metadata(p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, size: 18, color: p.textMuted),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final div in ArchiveDivision.values) ...[
                        CodexChip(
                          label: div.label,
                          selected: _division == div,
                          dotColor: div.accentColor,
                          onTap: () => setState(() => _division = div),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  style: CodexTypography.body(p.textPrimary),
                  decoration: InputDecoration(
                    hintText:
                        'Search ${_division.label.toLowerCase()} by title or code...',
                    prefixIcon: Icon(Icons.search, size: 18, color: p.textMuted),
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: CodexSectionCard(
                            padding: const EdgeInsets.all(18),
                            child: Text(
                              'No matching ${_division.pluralNoun.toLowerCase()} found.',
                              style: CodexTypography.body(p.textMuted),
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: items.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final item = items[i];
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => Navigator.of(context).pop(item.picked),
                              child: CodexSectionCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                glowColor: _division.accentColor,
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.pillSurface,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: p.border),
                                      ),
                                      child: Text(
                                        item.picked.code,
                                        style: CodexTypography.artifactId(
                                          p.accent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.picked.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: CodexTypography.button(
                                              p.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            item.subtitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: CodexTypography.metadata(
                                              p.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      Icons.link,
                                      size: 16,
                                      color: p.accent,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<({CodexPickedLog picked, String subtitle})> _resolveItems() {
    final q = _query.trim().toLowerCase();

    if (_division == ArchiveDivision.artifacts) {
      final arts =
          ref.watch(approvedArtifactsProvider).valueOrNull ?? const <Artifact>[];
      return arts
          .where((a) => a.visibility != ArtifactVisibility.hidden)
          .where(
            (a) =>
                q.isEmpty ||
                a.title.toLowerCase().contains(q) ||
                a.bracketedCode.toLowerCase().contains(q) ||
                a.anomalyClassDisplay.toLowerCase().contains(q) ||
                a.historicalOrigin.toLowerCase().contains(q),
          )
          .map(
            (a) => (
              picked: CodexPickedLog(
                division: ArchiveDivision.artifacts,
                id: a.id,
                code: a.bracketedCode,
                title: a.title,
              ),
              subtitle: '${a.anomalyClassDisplay} · ${a.historicalOrigin}',
            ),
          )
          .toList();
    }

    final loreList =
        ref.watch(loreDivisionEntriesProvider(_division)).valueOrNull ??
        const <LoreEntry>[];
    return loreList
        .where(
          (e) =>
              q.isEmpty ||
              e.title.toLowerCase().contains(q) ||
              e.entryCode.toLowerCase().contains(q) ||
              e.originOrDomain.toLowerCase().contains(q),
        )
        .map(
          (e) => (
            picked: CodexPickedLog(
              division: _division,
              id: e.id,
              code: e.entryCode,
              title: e.title,
            ),
            subtitle: '${e.classification} · ${e.originOrDomain}',
          ),
        )
        .toList();
  }
}
