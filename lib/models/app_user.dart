import 'package:cloud_firestore/cloud_firestore.dart';
import 'lore_entry.dart';

/// Authoritative Truth Points rules & Level-2 Scribe threshold.
abstract final class CodexTruthPoints {
  static const int level2Threshold = 25;
  static const int storyOpen = 2;
  static const int storyComplete = 4;
  static const int voteArtifact = 2;
  static const int logCreate = 5;

  static String artifactOpenClaim(String artifactId) => 'open_art_$artifactId';
  static String artifactCompleteClaim(String artifactId) =>
      'complete_art_$artifactId';
  static String loreOpenClaim(ArchiveDivision division, String entryId) =>
      'open_lore_${division.name}_$entryId';
  static String loreCompleteClaim(ArchiveDivision division, String entryId) =>
      'complete_lore_${division.name}_$entryId';
  static String voteArtifactClaim(String artifactId) => 'vote_art_$artifactId';
  static String createLogClaim(String divisionKey, String docId) =>
      'create_${divisionKey}_$docId';
}

enum UserRole {
  reader('READER', 'The Seeker'),
  author('AUTHOR', 'The Seer'),
  moderator('MODERATOR', 'The Inquisitor'),
  admin('ADMIN', 'The Overseer'),
  // Secretive singleton sovereign role: retained internally, never surfaced in UI labels.
  superAdmin('SUPER_ADMIN', 'The Overseer', secretTitle: 'The Puppeteer');

  const UserRole(
    this.firestoreValue,
    this.defaultInUniverseTitle, {
    this.secretTitle,
  });
  final String firestoreValue;
  final String defaultInUniverseTitle;
  final String? secretTitle;

  bool get isSuperAdmin => this == UserRole.superAdmin;
  bool get isAdmin =>
      this == UserRole.admin || this == UserRole.superAdmin;
  bool get isCouncil => this == UserRole.moderator || isAdmin;

  static UserRole fromString(String? value) => UserRole.values.firstWhere(
    (r) => r.firestoreValue.toUpperCase() == value?.toUpperCase(),
    orElse: () => UserRole.reader,
  );
}

class AppUser {
  const AppUser({
    required this.uid,
    required this.displayName,
    required this.email,
    this.role = UserRole.reader,
    this.inUniverseRole = 'The Seeker',
    this.vanguardBranch,
    this.authorBranch,
    this.truthPoints = 0,
    this.assignedLevel,
    this.bookmarkedArtifactIds = const [],
    required this.createdAt,
  });

  static const level2Branches = <String>[
    'The Adventurer',
    'The Enforcer',
    'The Architect',
    'The Observer',
  ];

  static const level3Branches = <String>[
    'The Seer',
    'The Sage',
  ];

  final String uid;
  final String displayName;
  final String email;
  final UserRole role;
  final String inUniverseRole;
  final String? vanguardBranch;
  final String? authorBranch;
  final int truthPoints;
  final int? assignedLevel;
  final List<String> bookmarkedArtifactIds;
  final DateTime createdAt;

  /// Truth Points only progress users up to Level 3.
  /// Level 4 (The Inquisitor) requires Admin/Super Admin assignment;
  /// Level 5 (The Overseer) requires Super Admin assignment.
  int get hierarchyLevel {
    final tpLevel = switch (truthPoints) {
      >= 100 => 3,
      >= 25 => 2,
      _ => 1,
    };
    final roleFloor = switch (role) {
      UserRole.superAdmin => 5,
      UserRole.admin => 5,
      UserRole.moderator => 4,
      UserRole.author => 3,
      UserRole.reader => 1,
    };
    final granted = (assignedLevel ?? 1).clamp(1, 5);
    var resolved = tpLevel > roleFloor ? tpLevel : roleFloor;
    if (granted > resolved) resolved = granted;
    return resolved;
  }

  /// Only Level 2+ users (>= 25 Truth Points) or elevated roles can create logs.
  bool get canCreateLogs => hierarchyLevel >= 2;

  /// Returns selectable lore branches for the user's current level (2 or 3).
  List<String> get availableBranches => switch (hierarchyLevel) {
    2 => level2Branches,
    3 => level3Branches,
    _ => const [],
  };

  /// Returns the active branch name for Level 2 or Level 3, or null until chosen.
  String? get activeBranch => switch (hierarchyLevel) {
    2 => level2Branches.contains(vanguardBranch) ? vanguardBranch! : null,
    3 => level3Branches.contains(authorBranch) ? authorBranch! : null,
    _ => null,
  };

  /// True when a Level 2 or Level 3 user has not yet sealed their permanent branch.
  bool get hasPendingBranchChoice => switch (hierarchyLevel) {
    2 => !level2Branches.contains(vanguardBranch),
    3 => !level3Branches.contains(authorBranch),
    _ => false,
  };

  /// Maps the user's current hierarchy tier/branch to its About Us tarot card ID,
  /// or null when Level 2/3 selection is still pending.
  String? get assignedTarotRoleId => switch (hierarchyLevel) {
    1 => 'seeker',
    2 || 3 => tarotIdForBranch(activeBranch),
    4 => 'inquisitor',
    >= 5 => 'overseer',
    _ => null,
  };

  /// True only when [roleId] is one of the selectable callings for the user's
  /// current tier and they have not yet made their permanent selection.
  bool canSelectTarotRole(String roleId) {
    if (!hasPendingBranchChoice) return false;
    final branchTitle = branchTitleForTarotId(roleId);
    return branchTitle != null && availableBranches.contains(branchTitle);
  }

  static String? tarotIdForBranch(String? branch) => switch (branch) {
    'The Adventurer' => 'adventurer',
    'The Enforcer' => 'enforcer',
    'The Architect' => 'architect',
    'The Observer' => 'observer',
    'The Seer' => 'seer',
    'The Sage' => 'sage',
    _ => null,
  };

  static String? branchTitleForTarotId(String roleId) => switch (roleId) {
    'adventurer' => 'The Adventurer',
    'enforcer' => 'The Enforcer',
    'architect' => 'The Architect',
    'observer' => 'The Observer',
    'seer' => 'The Seer',
    'sage' => 'The Sage',
    _ => null,
  };

  bool canAssignLevel(int targetLevel) {
    if (targetLevel <= 4) return role.isAdmin;
    if (targetLevel == 5) return role.isSuperAdmin;
    return false;
  }

  bool canAssignRole(UserRole targetRole) {
    // Only 1 Super Admin may exist (set directly in Firestore).
    if (targetRole == UserRole.superAdmin) return false;
    if (targetRole == UserRole.admin) return role.isSuperAdmin;
    return role.isAdmin;
  }

  int get truthPointsToLevel2 =>
      (CodexTruthPoints.level2Threshold - truthPoints).clamp(
        0,
        CodexTruthPoints.level2Threshold,
      );

  static const _autoGeneratedTitles = <String>{
    'The Seeker',
    'The Vanguard',
    'The Adventurer',
    'The Enforcer',
    'The Architect',
    'The Observer',
    'The Scholar',
    'The Seer',
    'The Sage',
    'The Inquisitor',
    'The Overseer',
    'The Puppeteer',
    // Legacy rank titles migrated automatically on load
    'The Initiate',
    'The Chronicler',
    'The Archivist',
    'The Ascendant Seeker',
    'The Clairvoyance',
    'The Senior Scribe',
    'The Grand Scribe',
    'The High Inquisitor',
  };

  static String titleFor({
    required UserRole role,
    required int level,
    String? vanguardBranch,
    String? authorBranch,
  }) {
    if (role == UserRole.superAdmin || role == UserRole.admin || level >= 5) {
      return 'The Overseer';
    }
    if (role == UserRole.moderator || level == 4) {
      return 'The Inquisitor';
    }
    if (role == UserRole.author || level == 3) {
      return level3Branches.contains(authorBranch)
          ? authorBranch!
          : 'The Scholar';
    }
    if (level == 2) {
      return level2Branches.contains(vanguardBranch)
          ? vanguardBranch!
          : 'The Vanguard';
    }
    return 'The Seeker';
  }

  /// Resolves the visible rank title, masking any secretive internal title.
  String get rankTitle {
    final trimmed = inUniverseRole.trim();
    if (trimmed.isNotEmpty && !_autoGeneratedTitles.contains(trimmed)) {
      return trimmed;
    }
    return titleFor(
      role: role,
      level: hierarchyLevel,
      vanguardBranch: vanguardBranch,
      authorBranch: authorBranch,
    );
  }

  static Map<String, dynamic> newReaderFirestoreMap({
    required String displayName,
    required String email,
    required Object createdAt,
  }) => {
    'displayName': displayName,
    'email': email,
    'role': UserRole.reader.firestoreValue,
    'inUniverseRole': UserRole.reader.defaultInUniverseTitle,
    'vanguardBranch': null,
    'truthPoints': 0,
    'bookmarkedArtifactIds': const <String>[],
    'createdAt': createdAt,
  };

  AppUser copyWith({
    String? displayName,
    String? email,
    UserRole? role,
    String? inUniverseRole,
    String? vanguardBranch,
    String? authorBranch,
    int? truthPoints,
    int? assignedLevel,
    List<String>? bookmarkedArtifactIds,
    DateTime? createdAt,
  }) => AppUser(
    uid: uid,
    displayName: displayName ?? this.displayName,
    email: email ?? this.email,
    role: role ?? this.role,
    inUniverseRole: inUniverseRole ?? this.inUniverseRole,
    vanguardBranch: vanguardBranch ?? this.vanguardBranch,
    authorBranch: authorBranch ?? this.authorBranch,
    truthPoints: truthPoints ?? this.truthPoints,
    assignedLevel: assignedLevel ?? this.assignedLevel,
    bookmarkedArtifactIds: bookmarkedArtifactIds ?? this.bookmarkedArtifactIds,
    createdAt: createdAt ?? this.createdAt,
  );

  Map<String, dynamic> toMap() => {
    'displayName': displayName,
    'email': email,
    'role': role.firestoreValue,
    'inUniverseRole': inUniverseRole,
    'vanguardBranch': vanguardBranch,
    if (authorBranch != null) 'authorBranch': authorBranch,
    'truthPoints': truthPoints,
    if (assignedLevel != null) 'assignedLevel': assignedLevel,
    'bookmarkedArtifactIds': bookmarkedArtifactIds,
    'createdAt': Timestamp.fromDate(createdAt),
  };

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    final role = UserRole.fromString(map['role'] as String?);
    final truthPoints = (map['truthPoints'] as num?)?.toInt() ?? 0;
    final rawAssigned = (map['assignedLevel'] as num?)?.toInt();
    final assignedLevel = rawAssigned?.clamp(1, 5);
    final rawCreated = map['createdAt'];
    final created = switch (rawCreated) {
      Timestamp t => t.toDate(),
      String s => DateTime.tryParse(s) ?? DateTime.now(),
      _ => DateTime.now(),
    };
    final draft = AppUser(
      uid: uid,
      displayName: (map['displayName'] as String?) ?? 'Seer',
      email: (map['email'] as String?) ?? '',
      role: role,
      inUniverseRole:
          (map['inUniverseRole'] as String?) ?? role.defaultInUniverseTitle,
      vanguardBranch: map['vanguardBranch'] as String?,
      authorBranch: map['authorBranch'] as String?,
      truthPoints: truthPoints,
      assignedLevel: assignedLevel,
      bookmarkedArtifactIds:
          (map['bookmarkedArtifactIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      createdAt: created,
    );
    return AppUser(
      uid: draft.uid,
      displayName: draft.displayName,
      email: draft.email,
      role: draft.role,
      inUniverseRole: draft.rankTitle,
      vanguardBranch: draft.vanguardBranch,
      authorBranch: draft.authorBranch,
      truthPoints: draft.truthPoints,
      assignedLevel: draft.assignedLevel,
      bookmarkedArtifactIds: draft.bookmarkedArtifactIds,
      createdAt: draft.createdAt,
    );
  }
}
