import 'package:material_ui/material_ui.dart';
import '../core/markup/codex_markup.dart';
import 'artifact.dart';
import 'lore_entry.dart';

/// Represents an Admin-selected featured dossier across any Archive division.
@immutable
class FeaturedChapterEntry {
  const FeaturedChapterEntry({
    required this.division,
    required this.entryId,
    required this.chapterLabel,
    required this.title,
    required this.originTag,
    required this.synopsis,
    this.accentHex = '#A679CF',
  });

  final ArchiveDivision division;
  final String entryId;
  final String chapterLabel;
  final String title;
  final String originTag;
  final String synopsis;
  final String accentHex;

  Color get accentColor =>
      CodexMarkup.tryParseColor(accentHex) ?? division.accentColor;

  String get key => '${division.name}:$entryId';

  factory FeaturedChapterEntry.fromArtifact(Artifact a) {
    final cleanDescription = a.isSectionHidden(ArtifactSection.description)
        ? ''
        : CodexMarkup.stripTags(a.description, maskClassified: true).trim();
    final cleanSynopsis = cleanDescription.isNotEmpty
        ? cleanDescription
        : CodexMarkup.stripTags(
            a.chapterContent,
            maskClassified: true,
          ).trim();
    return FeaturedChapterEntry(
      division: ArchiveDivision.artifacts,
      entryId: a.id,
      chapterLabel: a.bracketedCode.toUpperCase(),
      title: a.title,
      originTag: a.historicalOrigin,
      synopsis: cleanSynopsis,
      accentHex: CodexMarkup.formatColorHex(a.anomalyClassColor),
    );
  }

  factory FeaturedChapterEntry.fromLoreEntry(LoreEntry e) {
    final cleanSynopsis = e.summary.trim().isNotEmpty
        ? e.summary.trim()
        : CodexMarkup.stripTags(
            e.dossierContent,
            maskClassified: true,
          ).trim();
    return FeaturedChapterEntry(
      division: e.division,
      entryId: e.id,
      chapterLabel: '${e.division.label.toUpperCase()} · ${e.entryCode}',
      title: e.title,
      originTag: e.originOrDomain,
      synopsis: cleanSynopsis,
      accentHex: CodexMarkup.formatColorHex(e.classificationColor),
    );
  }

  Map<String, dynamic> toMap() => {
    'division': division.name,
    'entryId': entryId,
    'chapterLabel': chapterLabel,
    'title': title,
    'originTag': originTag,
    'synopsis': synopsis,
    'accentHex': accentHex,
  };

  static FeaturedChapterEntry? tryFromMap(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final entryId = (map['entryId'] as String?)?.trim() ?? '';
    final title = (map['title'] as String?)?.trim() ?? '';
    if (entryId.isEmpty || title.isEmpty) return null;

    final divName = (map['division'] as String?)?.trim();
    final division = ArchiveDivision.values.firstWhere(
      (d) => d.name == divName,
      orElse: () => ArchiveDivision.artifacts,
    );
    return FeaturedChapterEntry(
      division: division,
      entryId: entryId,
      chapterLabel:
          (map['chapterLabel'] as String?)?.trim() ??
          division.label.toUpperCase(),
      title: title,
      originTag: (map['originTag'] as String?)?.trim() ?? 'Archive',
      synopsis: (map['synopsis'] as String?)?.trim() ?? '',
      accentHex: (map['accentHex'] as String?)?.trim() ?? '#A679CF',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FeaturedChapterEntry &&
      other.division == division &&
      other.entryId == entryId &&
      other.chapterLabel == chapterLabel &&
      other.title == title &&
      other.originTag == originTag &&
      other.synopsis == synopsis &&
      other.accentHex == accentHex;

  @override
  int get hashCode => Object.hash(
    division,
    entryId,
    chapterLabel,
    title,
    originTag,
    synopsis,
    accentHex,
  );
}

class LoreConfig {
  const LoreConfig({
    this.organizationName = 'Codex Catalogue',
    this.leaderTitle = 'The Overseer',
    this.labelFormat = 'Artifact [{NUMBER}]',
    this.downvoteThreshold = -10,
    this.anomalyClasses = const [
      'Beneficial',
      'Harmless',
      'Cursed',
      'Dangerous',
    ],
    this.historicalOrigins = const [
      'Ancient Egypt',
      'Rome',
      'Athens',
      'Multiverse',
      'Mesopotamia',
      'Modern Era',
    ],
    this.featuredChapters = const [],
  });

  final String organizationName;
  final String leaderTitle;
  final String labelFormat;
  final int downvoteThreshold;
  final List<String> anomalyClasses;
  final List<String> historicalOrigins;
  final List<FeaturedChapterEntry> featuredChapters;

  factory LoreConfig.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const LoreConfig();
    final rawFeatured = map['featuredChapters'] as List<dynamic>? ?? const [];
    return LoreConfig(
      organizationName:
          (map['organizationName'] as String?) ?? 'Codex Catalogue',
      leaderTitle: (map['leaderTitle'] as String?) ?? 'The Overseer',
      labelFormat: (map['labelFormat'] as String?) ?? 'Artifact [{NUMBER}]',
      downvoteThreshold: (map['downvoteThreshold'] as num?)?.toInt() ?? -10,
      anomalyClasses:
          (map['anomalyClasses'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['Beneficial', 'Harmless', 'Cursed', 'Dangerous'],
      historicalOrigins:
          (map['historicalOrigins'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [
            'Ancient Egypt',
            'Rome',
            'Athens',
            'Multiverse',
            'Mesopotamia',
            'Modern Era',
          ],
      featuredChapters: rawFeatured
          .map(FeaturedChapterEntry.tryFromMap)
          .whereType<FeaturedChapterEntry>()
          .toList(),
    );
  }
}
