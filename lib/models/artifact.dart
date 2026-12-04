import 'dart:ui' show Color;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/theme/codex_tokens.dart';
import 'codex_backdrop_style.dart';

enum ArtifactSection {
  description('description', 'Description'),
  illustration('illustration', 'Relic illustration'),
  recovery('recovery', 'Adventurer recovery log'),
  chapter('chapter', 'Discoverer POV chapter');

  const ArtifactSection(this.key, this.label);
  final String key;
  final String label;

  bool get isCustomizable => this != ArtifactSection.chapter;

  static ArtifactSection? fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final s in values) {
      if (s.key == normalized) return s;
    }
    return null;
  }

  static List<ArtifactSection> normalizeOrder(List<dynamic>? raw) {
    final ordered = <ArtifactSection>[];
    if (raw != null) {
      for (final item in raw) {
        final parsed = fromKey(item?.toString());
        if (parsed != null && !ordered.contains(parsed)) {
          ordered.add(parsed);
        }
      }
    }
    for (final fallback in kDefaultArtifactSectionOrder) {
      if (!ordered.contains(fallback)) ordered.add(fallback);
    }
    return List.unmodifiable(ordered);
  }
}

const kDefaultArtifactSectionOrder = <ArtifactSection>[
  ArtifactSection.description,
  ArtifactSection.illustration,
  ArtifactSection.recovery,
  ArtifactSection.chapter,
];

enum ArtifactImageFit {
  contain('contain', 'Fit Inside'),
  cover('cover', 'Fill Frame');

  const ArtifactImageFit(this.key, this.label);
  final String key;
  final String label;

  static ArtifactImageFit fromKey(String? raw) => values.firstWhere(
    (e) => e.key == raw?.trim().toLowerCase(),
    orElse: () => ArtifactImageFit.contain,
  );
}

enum ArtifactImageSize {
  compact('compact', 'Compact', 210),
  standard('standard', 'Standard', 340),
  tall('tall', 'Tall', 480);

  const ArtifactImageSize(this.key, this.label, this.maxHeight);
  final String key;
  final String label;
  final double maxHeight;

  static ArtifactImageSize fromKey(String? raw) => values.firstWhere(
    (e) => e.key == raw?.trim().toLowerCase(),
    orElse: () => ArtifactImageSize.standard,
  );
}

enum ArtifactImageFrameStyle {
  gold('gold', 'Gold Border'),
  anomaly('anomaly', 'Class Glow'),
  crimson('crimson', 'Crimson Seal'),
  minimal('minimal', 'Borderless'),
  classified('classified', 'Lv.5+ Sealed');

  const ArtifactImageFrameStyle(this.key, this.label);
  final String key;
  final String label;

  static ArtifactImageFrameStyle fromKey(String? raw) => values.firstWhere(
    (e) => e.key == raw?.trim().toLowerCase(),
    orElse: () => ArtifactImageFrameStyle.gold,
  );
}

enum ArtifactStatus {
  draft('DRAFT', 'Draft'),
  pending('PENDING', 'Pending review'),
  approved('APPROVED', 'Published'),
  rejected('REJECTED', 'Rejected');

  const ArtifactStatus(this.firestoreValue, this.displayLabel);
  final String firestoreValue;
  final String displayLabel;

  static ArtifactStatus fromString(String? val) =>
      ArtifactStatus.values.firstWhere(
        (e) => e.firestoreValue.toUpperCase() == val?.toUpperCase(),
        orElse: () => ArtifactStatus.pending,
      );
}

enum ArtifactVisibility {
  public('PUBLIC'),
  flagged('FLAGGED'),
  hidden('HIDDEN');

  const ArtifactVisibility(this.firestoreValue);
  final String firestoreValue;

  static ArtifactVisibility fromString(String? val) =>
      ArtifactVisibility.values.firstWhere(
        (e) => e.firestoreValue.toUpperCase() == val?.toUpperCase(),
        orElse: () => ArtifactVisibility.public,
      );
}

class Artifact {
  const Artifact({
    required this.id,
    this.artifactNumber,
    required this.title,
    this.description = '',
    required this.anomalyClass,
    this.anomalyClassLabel,
    this.anomalyScope = 'Mortal / Localized',
    required this.historicalOrigin,
    required this.discovererPerspective,
    required this.adventurerRecoveryNote,
    required this.clairvoyanceName,
    required this.chapterContent,
    this.imageUrls = const [],
    this.stagedImageBase64,
    this.illustrationCaption,
    this.illustrationFit = ArtifactImageFit.contain,
    this.illustrationSize = ArtifactImageSize.standard,
    this.illustrationFrame = ArtifactImageFrameStyle.gold,
    this.sectionOrder = kDefaultArtifactSectionOrder,
    this.sectionTitles = const {},
    this.hiddenSections = const {},
    this.redactedIllustrationText,
    this.memorandums = const [],
    this.memorandumsHidden = false,
    this.backdropStyle,
    this.hasPendingRevision = false,
    this.pendingRevision,
    required this.authorId,
    this.status = ArtifactStatus.pending,
    this.visibility = ArtifactVisibility.public,
    this.isOfficialCanon = false,
    this.upvotes = 0,
    this.downvotes = 0,
    this.downvoteThreshold = -10,
    required this.updatedAt,
  });

  final String id;
  final int? artifactNumber;
  final String title;
  final String description;
  final AnomalyClass anomalyClass;
  final String? anomalyClassLabel;
  final String anomalyScope;

  /// Full authored anomaly classification label, falling back to [anomalyClass.label].
  String get anomalyClassDisplay {
    final custom = anomalyClassLabel?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : anomalyClass.label;
  }

  /// Matching preset tier when [anomalyClassDisplay] belongs to one of the four
  /// base categories, or `null` for independent custom classes such as `???`.
  AnomalyClass? get matchedBaseAnomalyClass =>
      AnomalyClass.tryFromString(anomalyClassDisplay);

  /// Badge/glow accent color for [anomalyClassDisplay], using a neutral gilded
  /// Codex accent when independent of all four preset categories.
  Color get anomalyClassColor =>
      matchedBaseAnomalyClass?.color ?? AnomalyClass.unclassifiedColor;
  final String historicalOrigin;
  final String discovererPerspective;
  final String adventurerRecoveryNote;
  final String clairvoyanceName;
  final String chapterContent;
  final List<String> imageUrls;
  final String? stagedImageBase64;
  final String? illustrationCaption;
  final ArtifactImageFit illustrationFit;
  final ArtifactImageSize illustrationSize;
  final ArtifactImageFrameStyle illustrationFrame;
  final List<ArtifactSection> sectionOrder;
  final Map<String, String> sectionTitles;
  final Set<ArtifactSection> hiddenSections;
  final String? redactedIllustrationText;
  final List<String> memorandums;
  final bool memorandumsHidden;

  static final _memorandumKeyPattern = RegExp(r'^memorandum_\d+$');

  static bool isValidSectionTitleKey(String key) =>
      ArtifactSection.fromKey(key) != null ||
      key == 'memorandums' ||
      _memorandumKeyPattern.hasMatch(key);

  String get memorandumsSectionTitle =>
      _normalizeOptionalText(sectionTitles['memorandums']) ?? 'MEMORANDUMS';

  String memorandumTitleAt(int index) =>
      _normalizeOptionalText(sectionTitles['memorandum_$index']) ??
      'MEMORANDUM ${(index + 1).toString().padLeft(2, '0')}';

  bool isSectionHidden(ArtifactSection section) =>
      section.isCustomizable && hiddenSections.contains(section);

  /// Section title shown in Transcribe studio (`section.label` unless renamed).
  String composerTitleFor(ArtifactSection section) {
    final custom = sectionTitles[section.key]?.trim();
    return (custom != null && custom.isNotEmpty) ? custom : section.label;
  }

  /// Heading shown in Reader cards (preserves existing uppercase defaults unless renamed).
  String readerTitleFor(ArtifactSection section) {
    final custom = sectionTitles[section.key]?.trim();
    if (custom != null && custom.isNotEmpty) return custom;
    return switch (section) {
      ArtifactSection.description => 'LOG DESCRIPTION',
      ArtifactSection.recovery => 'ADVENTURER RECOVERY LOG',
      ArtifactSection.illustration || ArtifactSection.chapter => '',
    };
  }

  String? get customRedactedCaption =>
      _normalizeOptionalText(redactedIllustrationText);

  String? get customIllustrationCaption =>
      _normalizeOptionalText(illustrationCaption);
  final CodexBackdropStyle? backdropStyle;
  final bool hasPendingRevision;
  final Map<String, dynamic>? pendingRevision;
  final String authorId;
  final ArtifactStatus status;
  final ArtifactVisibility visibility;
  final bool isOfficialCanon;
  final int upvotes;
  final int downvotes;
  final int downvoteThreshold;
  final DateTime updatedAt;

  int get rating => upvotes - downvotes;

  bool get isFlagged =>
      visibility == ArtifactVisibility.flagged || rating <= downvoteThreshold;

  static String formatFourDigitNumber(int number) =>
      number.clamp(0, 9999).toString().padLeft(4, '0');

  static bool isValidFourDigitNumber(
    String input, {
    bool allowReservedZero = false,
  }) {
    final trimmed = input.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(trimmed)) return false;
    final parsed = int.parse(trimmed);
    return allowReservedZero ? parsed >= 0 : parsed >= 1;
  }

  /// Lowest positive incremental number (`>= 1`) not present in [usedNumbers].
  /// Numbers `<= 0` (including reserved `0000`) are ignored.
  static int nextAvailableNumber(Iterable<int?> usedNumbers) {
    final used = usedNumbers.whereType<int>().where((n) => n >= 1).toSet();
    var next = 1;
    while (used.contains(next) && next < 9999) {
      next++;
    }
    return next;
  }

  /// Assigns sequential `1..N` numbers for positive-numbered items (`>= 1`),
  /// returning only `{id: nextNumber}` entries that changed. Reserved `0000`
  /// entries stay untouched.
  static Map<String, int> computeSequentialReindex<T>(
    Iterable<T> items, {
    required String Function(T) idOf,
    required int? Function(T) numberOf,
    required DateTime Function(T) updatedAtOf,
  }) {
    final numbered = items.where((item) => (numberOf(item) ?? 0) >= 1).toList()
      ..sort((a, b) {
        final byNum = numberOf(a)!.compareTo(numberOf(b)!);
        if (byNum != 0) return byNum;
        final byDate = updatedAtOf(a).compareTo(updatedAtOf(b));
        if (byDate != 0) return byDate;
        return idOf(a).compareTo(idOf(b));
      });

    final updates = <String, int>{};
    var nextNumber = 1;
    for (final item in numbered) {
      if (numberOf(item) != nextNumber) {
        updates[idOf(item)] = nextNumber;
      }
      nextNumber++;
    }
    return updates;
  }

  /// Next available incremental catalog number starting at 0001 (0000 is
  /// reserved for important lore logs).
  static int nextIncrementalNumber(Iterable<Artifact> approvedArtifacts) =>
      nextAvailableNumber(approvedArtifacts.map((a) => a.artifactNumber));

  /// Computes sequential `[0001..N]` reassignments for remaining approved
  /// artifacts after a published entry (`>= 1`) is retracted or removed.
  /// Important lore entries numbered `0000` keep their reserved slot untouched.
  static Map<String, int> computeApprovedReindex(
    Iterable<Artifact> remainingApproved,
  ) => computeSequentialReindex(
    remainingApproved,
    idOf: (a) => a.id,
    numberOf: (a) => a.artifactNumber,
    updatedAtOf: (a) => a.updatedAt,
  );

  String get numberCode => artifactNumber == null
      ? '----'
      : formatFourDigitNumber(artifactNumber!);

  String get bracketedCode => 'Artifact [$numberCode]';

  String get formattedLabel => '$bracketedCode - $title';

  String get signedRating => rating >= 0 ? '+$rating' : '−${rating.abs()}';

  String? get primaryImageUrl =>
      imageUrls.isNotEmpty && imageUrls.first.trim().isNotEmpty
          ? imageUrls.first.trim()
          : null;

  static String? _normalizeOptionalText(String? raw) {
    final trimmed = raw?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  Artifact copyWith({
    String? id,
    int? artifactNumber,
    bool clearArtifactNumber = false,
    String? title,
    String? description,
    AnomalyClass? anomalyClass,
    String? anomalyClassLabel,
    bool clearAnomalyClassLabel = false,
    String? anomalyScope,
    String? historicalOrigin,
    String? discovererPerspective,
    String? adventurerRecoveryNote,
    String? clairvoyanceName,
    String? chapterContent,
    List<String>? imageUrls,
    String? stagedImageBase64,
    bool clearStagedImage = false,
    String? illustrationCaption,
    bool clearIllustrationCaption = false,
    ArtifactImageFit? illustrationFit,
    ArtifactImageSize? illustrationSize,
    ArtifactImageFrameStyle? illustrationFrame,
    List<ArtifactSection>? sectionOrder,
    Map<String, String>? sectionTitles,
    Set<ArtifactSection>? hiddenSections,
    String? redactedIllustrationText,
    bool clearRedactedIllustrationText = false,
    List<String>? memorandums,
    bool? memorandumsHidden,
    CodexBackdropStyle? backdropStyle,
    bool clearBackdropStyle = false,
    bool? hasPendingRevision,
    Map<String, dynamic>? pendingRevision,
    bool clearPendingRevision = false,
    String? authorId,
    ArtifactStatus? status,
    ArtifactVisibility? visibility,
    bool? isOfficialCanon,
    int? upvotes,
    int? downvotes,
    int? downvoteThreshold,
    DateTime? updatedAt,
  }) => Artifact(
    id: id ?? this.id,
    artifactNumber:
        clearArtifactNumber ? null : (artifactNumber ?? this.artifactNumber),
    title: title ?? this.title,
    description: description ?? this.description,
    anomalyClass: anomalyClass ?? this.anomalyClass,
    anomalyClassLabel: clearAnomalyClassLabel
        ? null
        : (anomalyClassLabel ?? this.anomalyClassLabel),
    anomalyScope: anomalyScope ?? this.anomalyScope,
    historicalOrigin: historicalOrigin ?? this.historicalOrigin,
    discovererPerspective: discovererPerspective ?? this.discovererPerspective,
    adventurerRecoveryNote:
        adventurerRecoveryNote ?? this.adventurerRecoveryNote,
    clairvoyanceName: clairvoyanceName ?? this.clairvoyanceName,
    chapterContent: chapterContent ?? this.chapterContent,
    imageUrls: imageUrls ?? this.imageUrls,
    stagedImageBase64:
        clearStagedImage ? null : (stagedImageBase64 ?? this.stagedImageBase64),
    illustrationCaption: clearIllustrationCaption
        ? null
        : (illustrationCaption ?? this.illustrationCaption),
    illustrationFit: illustrationFit ?? this.illustrationFit,
    illustrationSize: illustrationSize ?? this.illustrationSize,
    illustrationFrame: illustrationFrame ?? this.illustrationFrame,
    sectionOrder: sectionOrder ?? this.sectionOrder,
    sectionTitles: sectionTitles ?? this.sectionTitles,
    hiddenSections: hiddenSections ?? this.hiddenSections,
    redactedIllustrationText: clearRedactedIllustrationText
        ? null
        : (redactedIllustrationText ?? this.redactedIllustrationText),
    memorandums: memorandums ?? this.memorandums,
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
    visibility: visibility ?? this.visibility,
    isOfficialCanon: isOfficialCanon ?? this.isOfficialCanon,
    upvotes: upvotes ?? this.upvotes,
    downvotes: downvotes ?? this.downvotes,
    downvoteThreshold: downvoteThreshold ?? this.downvoteThreshold,
    updatedAt: updatedAt ?? this.updatedAt,
  );

  Map<String, dynamic> toMap() => {
    'artifactNumber': artifactNumber,
    'title': title,
    'description': description,
    'formattedLabel': formattedLabel,
    'anomalyClass': anomalyClassDisplay,
    'anomalyScope': anomalyScope,
    'historicalOrigin': historicalOrigin,
    'discovererPerspective': discovererPerspective,
    'adventurerRecoveryNote': adventurerRecoveryNote,
    'clairvoyanceName': clairvoyanceName,
    'chapterContent': chapterContent,
    'imageUrls': imageUrls,
    'stagedImageBase64': stagedImageBase64,
    if (customIllustrationCaption != null)
      'illustrationCaption': customIllustrationCaption,
    if (illustrationFit != ArtifactImageFit.contain)
      'illustrationFit': illustrationFit.key,
    if (illustrationSize != ArtifactImageSize.standard)
      'illustrationSize': illustrationSize.key,
    if (illustrationFrame != ArtifactImageFrameStyle.gold)
      'illustrationFrame': illustrationFrame.key,
    'sectionOrder': sectionOrder.map((s) => s.key).toList(),
    if (sectionTitles.isNotEmpty) 'sectionTitles': sectionTitles,
    if (hiddenSections.isNotEmpty)
      'hiddenSections': hiddenSections.map((s) => s.key).toList(),
    if (customRedactedCaption != null)
      'redactedIllustrationText': customRedactedCaption,
    'memorandums': memorandums,
    if (memorandumsHidden) 'memorandumsHidden': true,
    'backdropStyle': backdropStyle?.toMap(),
    'hasPendingRevision': hasPendingRevision,
    if (pendingRevision != null) 'pendingRevision': pendingRevision,
    'authorId': authorId,
    'status': status.firestoreValue,
    'visibility':
        (upvotes - downvotes) <= downvoteThreshold
            ? ArtifactVisibility.flagged.firestoreValue
            : visibility.firestoreValue,
    'isOfficialCanon': isOfficialCanon,
    'upvotes': upvotes,
    'downvotes': downvotes,
    'rating': rating,
    'downvoteThreshold': downvoteThreshold,
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  Map<String, dynamic> toJson() => {
    ...toMap(),
    'id': id,
    'updatedAt': updatedAt.toIso8601String(),
  };

  static Map<String, String> parseSectionTitles(Object? raw) {
    if (raw is! Map) return const {};
    final cleaned = <String, String>{};
    raw.forEach((k, v) {
      final rawKey = k?.toString().trim().toLowerCase() ?? '';
      final title = v?.toString().trim() ?? '';
      if (title.isNotEmpty && isValidSectionTitleKey(rawKey)) {
        cleaned[rawKey] = title;
      }
    });
    return Map.unmodifiable(cleaned);
  }

  static Set<ArtifactSection> parseHiddenSections(Object? raw) {
    if (raw is! List) return const {};
    final parsed = <ArtifactSection>{};
    for (final item in raw) {
      final section = ArtifactSection.fromKey(item?.toString());
      if (section != null && section.isCustomizable) {
        parsed.add(section);
      }
    }
    return Set.unmodifiable(parsed);
  }

  static List<String> parseMemorandums(Object? raw) {
    if (raw is! List) return const [];
    return List.unmodifiable(
      raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty),
    );
  }

  static Map<String, dynamic>? parseRevisionMap(Object? raw) {
    if (raw is! Map) return null;
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }

  Map<String, dynamic> toRevisionPayload() => {
    'title': title,
    'description': description,
    'anomalyClass': anomalyClassDisplay,
    'historicalOrigin': historicalOrigin,
    'adventurerRecoveryNote': adventurerRecoveryNote,
    'chapterContent': chapterContent,
    'sectionOrder': sectionOrder.map((s) => s.key).toList(),
    'sectionTitles': sectionTitles,
    'hiddenSections': hiddenSections.map((s) => s.key).toList(),
    'redactedIllustrationText': customRedactedCaption,
    'memorandums': memorandums,
    'memorandumsHidden': memorandumsHidden,
    'backdropStyle': backdropStyle?.toMap(),
    if (stagedImageBase64 != null) 'stagedImageBase64': stagedImageBase64,
    'illustrationCaption': customIllustrationCaption,
    'illustrationFit': illustrationFit.key,
    'illustrationSize': illustrationSize.key,
    'illustrationFrame': illustrationFrame.key,
  };

  Artifact withPendingRevision() {
    final rev = pendingRevision;
    if (!hasPendingRevision || rev == null) return this;
    final rawSectionOrder = rev['sectionOrder'];
    final hasBackdropKey = rev.containsKey('backdropStyle');
    final revBackdrop = hasBackdropKey
        ? CodexBackdropStyle.tryFromMap(rev['backdropStyle'])
        : backdropStyle;
    final revRawClass = rev['anomalyClass'] as String?;
    return copyWith(
      title: (rev['title'] as String?) ?? title,
      description: (rev['description'] as String?) ?? description,
      anomalyClass: revRawClass != null
          ? AnomalyClass.fromString(revRawClass)
          : anomalyClass,
      anomalyClassLabel: revRawClass != null
          ? _normalizeOptionalText(revRawClass)
          : anomalyClassLabel,
      clearAnomalyClassLabel:
          revRawClass != null && _normalizeOptionalText(revRawClass) == null,
      historicalOrigin:
          (rev['historicalOrigin'] as String?) ?? historicalOrigin,
      adventurerRecoveryNote:
          (rev['adventurerRecoveryNote'] as String?) ?? adventurerRecoveryNote,
      chapterContent: (rev['chapterContent'] as String?) ?? chapterContent,
      stagedImageBase64:
          (rev['stagedImageBase64'] as String?) ?? stagedImageBase64,
      illustrationCaption: rev.containsKey('illustrationCaption')
          ? _normalizeOptionalText(rev['illustrationCaption'] as String?)
          : illustrationCaption,
      clearIllustrationCaption:
          rev.containsKey('illustrationCaption') &&
          _normalizeOptionalText(rev['illustrationCaption'] as String?) == null,
      illustrationFit: rev.containsKey('illustrationFit')
          ? ArtifactImageFit.fromKey(rev['illustrationFit'] as String?)
          : illustrationFit,
      illustrationSize: rev.containsKey('illustrationSize')
          ? ArtifactImageSize.fromKey(rev['illustrationSize'] as String?)
          : illustrationSize,
      illustrationFrame: rev.containsKey('illustrationFrame')
          ? ArtifactImageFrameStyle.fromKey(rev['illustrationFrame'] as String?)
          : illustrationFrame,
      sectionOrder: rawSectionOrder is List
          ? ArtifactSection.normalizeOrder(rawSectionOrder)
          : sectionOrder,
      sectionTitles: rev.containsKey('sectionTitles')
          ? parseSectionTitles(rev['sectionTitles'])
          : sectionTitles,
      hiddenSections: rev.containsKey('hiddenSections')
          ? parseHiddenSections(rev['hiddenSections'])
          : hiddenSections,
      redactedIllustrationText: rev.containsKey('redactedIllustrationText')
          ? _normalizeOptionalText(rev['redactedIllustrationText'] as String?)
          : redactedIllustrationText,
      clearRedactedIllustrationText:
          rev.containsKey('redactedIllustrationText') &&
          _normalizeOptionalText(rev['redactedIllustrationText'] as String?) ==
              null,
      memorandums: rev.containsKey('memorandums')
          ? parseMemorandums(rev['memorandums'])
          : memorandums,
      memorandumsHidden:
          (rev['memorandumsHidden'] as bool?) ?? memorandumsHidden,
      backdropStyle: revBackdrop,
      clearBackdropStyle: hasBackdropKey && rev['backdropStyle'] == null,
    );
  }

  factory Artifact.fromMap(String id, Map<String, dynamic> map) {
    final rawUpdated = map['updatedAt'];
    final parsedDate = switch (rawUpdated) {
      Timestamp t => t.toDate(),
      String s => DateTime.tryParse(s) ?? DateTime.now(),
      _ => DateTime.now(),
    };
    final rawImages = map['imageUrls'];
    final rawSectionOrder = map['sectionOrder'];
    final rawClass = map['anomalyClass'] as String?;
    return Artifact(
      id: id,
      artifactNumber: (map['artifactNumber'] as num?)?.toInt(),
      title: (map['title'] as String?) ?? 'Untitled Artifact',
      description: (map['description'] as String?) ?? '',
      anomalyClass: AnomalyClass.fromString(rawClass),
      anomalyClassLabel: _normalizeOptionalText(rawClass),
      anomalyScope: (map['anomalyScope'] as String?) ?? 'Mortal / Localized',
      historicalOrigin: (map['historicalOrigin'] as String?) ?? 'Unknown Era',
      discovererPerspective:
          (map['discovererPerspective'] as String?) ?? 'Unknown Discoverer',
      adventurerRecoveryNote:
          (map['adventurerRecoveryNote'] as String?) ?? 'REDACTED',
      clairvoyanceName:
          (map['clairvoyanceName'] as String?) ?? 'Unknown Scribe',
      chapterContent: (map['chapterContent'] as String?) ?? '',
      imageUrls: rawImages is List
          ? rawImages.map((e) => e.toString()).toList()
          : const [],
      stagedImageBase64: map['stagedImageBase64'] as String?,
      illustrationCaption: _normalizeOptionalText(
        map['illustrationCaption'] as String?,
      ),
      illustrationFit: ArtifactImageFit.fromKey(
        map['illustrationFit'] as String?,
      ),
      illustrationSize: ArtifactImageSize.fromKey(
        map['illustrationSize'] as String?,
      ),
      illustrationFrame: ArtifactImageFrameStyle.fromKey(
        map['illustrationFrame'] as String?,
      ),
      sectionOrder: ArtifactSection.normalizeOrder(
        rawSectionOrder is List ? rawSectionOrder : null,
      ),
      sectionTitles: parseSectionTitles(map['sectionTitles']),
      hiddenSections: parseHiddenSections(map['hiddenSections']),
      redactedIllustrationText: _normalizeOptionalText(
        map['redactedIllustrationText'] as String?,
      ),
      memorandums: parseMemorandums(map['memorandums']),
      memorandumsHidden: (map['memorandumsHidden'] as bool?) ?? false,
      backdropStyle: CodexBackdropStyle.tryFromMap(map['backdropStyle']),
      hasPendingRevision: (map['hasPendingRevision'] as bool?) ?? false,
      pendingRevision: parseRevisionMap(map['pendingRevision']),
      authorId: (map['authorId'] as String?) ?? '',
      status: ArtifactStatus.fromString(map['status'] as String?),
      visibility: ArtifactVisibility.fromString(map['visibility'] as String?),
      isOfficialCanon: (map['isOfficialCanon'] as bool?) ?? false,
      upvotes: (map['upvotes'] as num?)?.toInt() ?? 0,
      downvotes: (map['downvotes'] as num?)?.toInt() ?? 0,
      downvoteThreshold: (map['downvoteThreshold'] as num?)?.toInt() ?? -10,
      updatedAt: parsedDate,
    );
  }
}
