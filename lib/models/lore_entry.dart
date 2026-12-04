import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import '../core/theme/codex_tokens.dart';
import 'artifact.dart';
import 'codex_backdrop_style.dart';

enum ArchiveDivision {
  artifacts(
    label: 'Artifacts',
    pluralNoun: 'Logs',
    glyph: '⚱',
    subtitle: 'Catalogued anomalous relics & clairvoyance memory logs',
    firestoreCollection: null,
    accentColor: Color(0xFFD2A94C),
  ),
  realms(
    label: 'Realm',
    pluralNoun: 'Realms',
    glyph: '❖',
    subtitle: 'Charted planes, fractured domains & veiled territories',
    firestoreCollection: 'realms',
    accentColor: Color(0xFF7FA3C7),
  ),
  groupsOfInterest(
    label: 'Group of Interest',
    pluralNoun: 'Factions',
    glyph: '⚐',
    subtitle: 'Clandestine covenants, orders & rival organizations',
    firestoreCollection: 'groups_of_interest',
    accentColor: Color(0xFFA679CF),
  ),
  entities(
    label: 'Entities',
    pluralNoun: 'Entities',
    glyph: '◈',
    subtitle: 'Sentient anomalies, Wardens & Veil-born manifestations',
    firestoreCollection: 'entities',
    accentColor: Color(0xFFD0604A),
  );

  const ArchiveDivision({
    required this.label,
    required this.pluralNoun,
    required this.glyph,
    required this.subtitle,
    required this.firestoreCollection,
    required this.accentColor,
  });

  final String label;
  final String pluralNoun;
  final String glyph;
  final String subtitle;
  final String? firestoreCollection;
  final Color accentColor;

  String? get codePrefix => switch (this) {
    ArchiveDivision.artifacts => null,
    ArchiveDivision.realms => 'RLM',
    ArchiveDivision.groupsOfInterest => 'GOI',
    ArchiveDivision.entities => 'ENT',
  };

  List<String> get classificationOptions => switch (this) {
    ArchiveDivision.artifacts => const [],
    ArchiveDivision.realms => const ['Stable', 'Fractured', 'Sealed', 'Abyssal'],
    ArchiveDivision.groupsOfInterest => const [
      'Allied',
      'Neutral',
      'Clandestine',
      'Hostile',
    ],
    ArchiveDivision.entities => const [
      'Beneficial',
      'Harmless',
      'Elusive',
      'Hostile',
    ],
  };

  String formatNumberCode(int number) {
    final fourDigit = Artifact.formatFourDigitNumber(number);
    return codePrefix != null ? '$codePrefix-$fourDigit' : fourDigit;
  }

  static int? parseEntryNumber(String? entryCode) {
    if (entryCode == null) return null;
    final match = RegExp(r'(\d+)$').firstMatch(entryCode.trim());
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  String get originFieldLabel => switch (this) {
    ArchiveDivision.artifacts => 'Historical Origin',
    ArchiveDivision.realms => 'Planar Coordinate',
    ArchiveDivision.groupsOfInterest => 'Sphere of Influence',
    ArchiveDivision.entities => 'Observed Domain',
  };

  List<String> get attributeKeys => switch (this) {
    ArchiveDivision.artifacts => const [],
    ArchiveDivision.realms => const [
      'Planar Stability',
      'Governing Force',
      'Entry Vector',
      'First Charted By',
    ],
    ArchiveDivision.groupsOfInterest => const [
      'Alignment',
      'Influence Scope',
      'Known Stronghold',
      'Dossier Scribe',
    ],
    ArchiveDivision.entities => const [
      'Threat Class',
      'Manifestation',
      'Containment Protocol',
      'Witness Perspective',
    ],
  };

  Color classificationColor(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final token in normalized.split('/')) {
      final t = token.trim();
      switch (t) {
        case 'beneficial':
        case 'stable':
        case 'allied':
        case 'sanctified':
          return AnomalyClass.beneficial.color;
        case 'harmless':
        case 'neutral':
        case 'charted':
        case 'dormant':
          return AnomalyClass.harmless.color;
        case 'cursed':
        case 'fractured':
        case 'clandestine':
        case 'elusive':
        case 'veiled':
          return AnomalyClass.cursed.color;
        case 'dangerous':
        case 'abyssal':
        case 'hostile':
        case 'sealed':
          return AnomalyClass.dangerous.color;
      }
    }
    return accentColor;
  }

  static const String loreSectionSummary = 'summary';
  static const String loreSectionDossier = 'dossier';
  static const List<String> defaultLoreSectionOrder = [
    loreSectionSummary,
    loreSectionDossier,
  ];

  static List<String> normalizeLoreSectionOrder(List<dynamic>? raw) {
    final out = <String>[];
    if (raw != null) {
      for (final item in raw) {
        final key = item?.toString().trim().toLowerCase();
        if ((key == loreSectionSummary || key == loreSectionDossier) &&
            !out.contains(key)) {
          out.add(key!);
        }
      }
    }
    for (final fallback in defaultLoreSectionOrder) {
      if (!out.contains(fallback)) out.add(fallback);
    }
    return List.unmodifiable(out);
  }
}

class LoreEntry {
  const LoreEntry({
    required this.id,
    required this.division,
    this.entryNumber,
    required this.entryCode,
    required this.title,
    required this.classification,
    required this.originOrDomain,
    required this.summary,
    required this.dossierContent,
    this.attributes = const {},
    this.attributeOrder = const [],
    this.hiddenFields = const {},
    this.loreSectionOrder = ArchiveDivision.defaultLoreSectionOrder,
    this.memorandums = const [],
    this.sectionTitles = const {},
    this.memorandumsHidden = false,
    this.backdropStyle,
    this.hasPendingRevision = false,
    this.pendingRevision,
    this.authorId,
    this.status = ArtifactStatus.approved,
    this.isOfficialCanon = false,
    this.isSeedEntry = false,
    required this.updatedAt,
  });

  final String id;
  final ArchiveDivision division;
  final int? entryNumber;
  final String entryCode;
  final String title;
  final String classification;
  final String originOrDomain;
  final String summary;
  final String dossierContent;
  final Map<String, String> attributes;
  final List<String> attributeOrder;
  final Set<String> hiddenFields;
  final List<String> loreSectionOrder;
  final List<String> memorandums;
  final Map<String, String> sectionTitles;
  final bool memorandumsHidden;

  static const String classificationKey = 'lore_classification';
  static const String originFieldKey = 'lore_origin';
  static const String summarySectionKey = 'summary';
  static const String dossierSectionKey = 'dossier';

  String get resolvedOriginLabel {
    final custom = sectionTitles[originFieldKey]?.trim();
    return (custom != null && custom.isNotEmpty)
        ? custom
        : division.originFieldLabel;
  }

  String get resolvedSummaryTitle {
    final custom = sectionTitles[summarySectionKey]?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : 'SYNOPSIS';
  }

  String get resolvedDossierTitle {
    final custom = sectionTitles[dossierSectionKey]?.trim();
    return (custom != null && custom.isNotEmpty)
        ? custom
        : 'ARCHIVED DOSSIER';
  }

  String get resolvedClassificationLabel {
    final custom = sectionTitles[classificationKey]?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : 'Classification';
  }

  bool isFieldHidden(String key) => hiddenFields.contains(key);

  List<String> get orderedAttributeKeys {
    final ordered = <String>[];
    if (attributeOrder.isNotEmpty) {
      for (final k in attributeOrder) {
        if (attributes.containsKey(k) &&
            !hiddenFields.contains(k) &&
            !ordered.contains(k)) {
          ordered.add(k);
        }
      }
    } else {
      for (final k in division.attributeKeys) {
        if (attributes.containsKey(k) && !hiddenFields.contains(k)) {
          ordered.add(k);
        }
      }
    }
    for (final k in attributes.keys) {
      if (!hiddenFields.contains(k) && !ordered.contains(k)) {
        ordered.add(k);
      }
    }
    return ordered;
  }

  String get memorandumsSectionTitle {
    final custom = sectionTitles['memorandums']?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : 'MEMORANDUMS';
  }
  final CodexBackdropStyle? backdropStyle;
  final bool hasPendingRevision;
  final Map<String, dynamic>? pendingRevision;
  final String? authorId;
  final ArtifactStatus status;
  final bool isOfficialCanon;
  final bool isSeedEntry;
  final DateTime updatedAt;

  int? get resolvedNumber =>
      entryNumber ?? ArchiveDivision.parseEntryNumber(entryCode);

  static int nextIncrementalNumber(Iterable<LoreEntry> approvedEntries) =>
      Artifact.nextAvailableNumber(approvedEntries.map((e) => e.resolvedNumber));

  static Map<String, int> computeApprovedReindex(
    Iterable<LoreEntry> remainingApproved,
  ) => Artifact.computeSequentialReindex(
    remainingApproved,
    idOf: (e) => e.id,
    numberOf: (e) => e.resolvedNumber,
    updatedAtOf: (e) => e.updatedAt,
  );

  String get formattedHeader => '[$entryCode] · $title';

  Color get classificationColor => division.classificationColor(classification);

  LoreEntry copyWith({
    String? id,
    ArchiveDivision? division,
    int? entryNumber,
    bool clearEntryNumber = false,
    String? entryCode,
    String? title,
    String? classification,
    String? originOrDomain,
    String? summary,
    String? dossierContent,
    Map<String, String>? attributes,
    List<String>? attributeOrder,
    Set<String>? hiddenFields,
    List<String>? loreSectionOrder,
    List<String>? memorandums,
    Map<String, String>? sectionTitles,
    bool? memorandumsHidden,
    CodexBackdropStyle? backdropStyle,
    bool clearBackdropStyle = false,
    bool? hasPendingRevision,
    Map<String, dynamic>? pendingRevision,
    bool clearPendingRevision = false,
    String? authorId,
    ArtifactStatus? status,
    bool? isOfficialCanon,
    bool? isSeedEntry,
    DateTime? updatedAt,
  }) => LoreEntry(
    id: id ?? this.id,
    division: division ?? this.division,
    entryNumber: clearEntryNumber ? null : (entryNumber ?? this.entryNumber),
    entryCode: entryCode ?? this.entryCode,
    title: title ?? this.title,
    classification: classification ?? this.classification,
    originOrDomain: originOrDomain ?? this.originOrDomain,
    summary: summary ?? this.summary,
    dossierContent: dossierContent ?? this.dossierContent,
    attributes: attributes ?? this.attributes,
    attributeOrder: attributeOrder ?? this.attributeOrder,
    hiddenFields: hiddenFields ?? this.hiddenFields,
    loreSectionOrder: loreSectionOrder ?? this.loreSectionOrder,
    memorandums: memorandums ?? this.memorandums,
    sectionTitles: sectionTitles ?? this.sectionTitles,
    memorandumsHidden: memorandumsHidden ?? this.memorandumsHidden,
    backdropStyle: clearBackdropStyle
        ? null
        : (backdropStyle ?? this.backdropStyle),
    hasPendingRevision: hasPendingRevision ?? this.hasPendingRevision,
    pendingRevision: clearPendingRevision
        ? null
        : (pendingRevision ?? this.pendingRevision),
    authorId: authorId ?? this.authorId,
    status: status ?? this.status,
    isOfficialCanon: isOfficialCanon ?? this.isOfficialCanon,
    isSeedEntry: isSeedEntry ?? this.isSeedEntry,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  static List<String> parseStringList(dynamic raw) {
    if (raw is! Iterable) return const [];
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  static Set<String> parseStringSet(dynamic raw) {
    if (raw is! Iterable) return const {};
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toSet();
  }

  Map<String, dynamic> toMap() => {
    if (entryNumber != null) 'entryNumber': entryNumber,
    'entryCode': entryCode,
    'title': title,
    'classification': classification,
    'originOrDomain': originOrDomain,
    'summary': summary,
    'dossierContent': dossierContent,
    'attributes': attributes,
    if (attributeOrder.isNotEmpty) 'attributeOrder': attributeOrder,
    if (hiddenFields.isNotEmpty) 'hiddenFields': hiddenFields.toList(),
    if (!_isDefaultSectionOrder(loreSectionOrder))
      'loreSectionOrder': loreSectionOrder,
    'memorandums': memorandums,
    if (sectionTitles.isNotEmpty) 'sectionTitles': sectionTitles,
    if (memorandumsHidden) 'memorandumsHidden': true,
    'backdropStyle': backdropStyle?.toMap(),
    'hasPendingRevision': hasPendingRevision,
    if (pendingRevision != null) 'pendingRevision': pendingRevision,
    if (authorId != null) 'authorId': authorId,
    'status': status.firestoreValue,
    'isOfficialCanon': isOfficialCanon,
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  static bool _isDefaultSectionOrder(List<String> order) =>
      order.length == 2 &&
      order[0] == ArchiveDivision.loreSectionSummary &&
      order[1] == ArchiveDivision.loreSectionDossier;

  Map<String, dynamic> toJson() => {
    ...toMap(),
    'id': id,
    'updatedAt': updatedAt.toIso8601String(),
  };

  Map<String, dynamic> toRevisionPayload() => {
    'title': title,
    'classification': classification,
    'originOrDomain': originOrDomain,
    'summary': summary,
    'dossierContent': dossierContent,
    'attributes': attributes,
    'attributeOrder': attributeOrder,
    'hiddenFields': hiddenFields.toList(),
    'loreSectionOrder': loreSectionOrder,
    'memorandums': memorandums,
    'sectionTitles': sectionTitles,
    'memorandumsHidden': memorandumsHidden,
    'backdropStyle': backdropStyle?.toMap(),
  };

  LoreEntry withPendingRevision() {
    final rev = pendingRevision;
    if (!hasPendingRevision || rev == null) return this;
    final rawAttrs = rev['attributes'];
    final parsedAttrs = rawAttrs is Map
        ? rawAttrs.map((k, v) => MapEntry(k.toString(), v.toString()))
        : attributes;
    final hasBackdropKey = rev.containsKey('backdropStyle');
    final revBackdrop = hasBackdropKey
        ? CodexBackdropStyle.tryFromMap(rev['backdropStyle'])
        : backdropStyle;
    return copyWith(
      title: (rev['title'] as String?) ?? title,
      classification: (rev['classification'] as String?) ?? classification,
      originOrDomain: (rev['originOrDomain'] as String?) ?? originOrDomain,
      summary: (rev['summary'] as String?) ?? summary,
      dossierContent: (rev['dossierContent'] as String?) ?? dossierContent,
      attributes: parsedAttrs,
      attributeOrder: rev.containsKey('attributeOrder')
          ? parseStringList(rev['attributeOrder'])
          : attributeOrder,
      hiddenFields: rev.containsKey('hiddenFields')
          ? parseStringSet(rev['hiddenFields'])
          : hiddenFields,
      loreSectionOrder: rev.containsKey('loreSectionOrder')
          ? ArchiveDivision.normalizeLoreSectionOrder(rev['loreSectionOrder'])
          : loreSectionOrder,
      memorandums: rev.containsKey('memorandums')
          ? Artifact.parseMemorandums(rev['memorandums'])
          : memorandums,
      sectionTitles: rev.containsKey('sectionTitles')
          ? Artifact.parseSectionTitles(rev['sectionTitles'])
          : sectionTitles,
      memorandumsHidden:
          (rev['memorandumsHidden'] as bool?) ?? memorandumsHidden,
      backdropStyle: revBackdrop,
      clearBackdropStyle: hasBackdropKey && rev['backdropStyle'] == null,
    );
  }

  factory LoreEntry.fromMap(
    String id,
    ArchiveDivision division,
    Map<String, dynamic> map,
  ) {
    final rawUpdated = map['updatedAt'];
    final parsedDate = switch (rawUpdated) {
      Timestamp t => t.toDate(),
      String s => DateTime.tryParse(s) ?? DateTime.now(),
      _ => DateTime.now(),
    };
    final rawAttrs = map['attributes'];
    final parsedAttrs = rawAttrs is Map
        ? rawAttrs.map((k, v) => MapEntry(k.toString(), v.toString()))
        : const <String, String>{};
    final entryCode = (map['entryCode'] as String?) ?? '---';
    final parsedNum =
        (map['entryNumber'] as num?)?.toInt() ??
        ArchiveDivision.parseEntryNumber(entryCode);

    return LoreEntry(
      id: id,
      division: division,
      entryNumber: parsedNum,
      entryCode: entryCode,
      title: (map['title'] as String?) ?? 'Untitled Dossier',
      classification: (map['classification'] as String?) ?? 'Veiled',
      originOrDomain: (map['originOrDomain'] as String?) ?? 'Uncharted',
      summary: (map['summary'] as String?) ?? '',
      dossierContent: (map['dossierContent'] as String?) ?? '',
      attributes: parsedAttrs,
      attributeOrder: parseStringList(map['attributeOrder']),
      hiddenFields: parseStringSet(map['hiddenFields']),
      loreSectionOrder: ArchiveDivision.normalizeLoreSectionOrder(
        map['loreSectionOrder'],
      ),
      memorandums: Artifact.parseMemorandums(map['memorandums']),
      sectionTitles: Artifact.parseSectionTitles(map['sectionTitles']),
      memorandumsHidden: (map['memorandumsHidden'] as bool?) ?? false,
      backdropStyle: CodexBackdropStyle.tryFromMap(map['backdropStyle']),
      hasPendingRevision: (map['hasPendingRevision'] as bool?) ?? false,
      pendingRevision: Artifact.parseRevisionMap(map['pendingRevision']),
      authorId: map['authorId'] as String?,
      status: ArtifactStatus.fromString(map['status'] as String?),
      isOfficialCanon: (map['isOfficialCanon'] as bool?) ?? false,
      isSeedEntry: false,
      updatedAt: parsedDate,
    );
  }
}
