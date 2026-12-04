import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_user.dart';

/// Privacy-safe public roster entry representing a user's current hierarchy assignment.
class HierarchyRosterEntry {
  const HierarchyRosterEntry({
    required this.uid,
    required this.displayName,
    required this.rankTitle,
    required this.assignedRoleId,
    required this.hierarchyLevel,
    required this.truthPoints,
  });

  final String uid;
  final String displayName;
  final String rankTitle;
  final String? assignedRoleId;
  final int hierarchyLevel;
  final int truthPoints;

  /// Builds a public roster entry from [user], keeping `superAdmin` masked as `'The Overseer'`.
  factory HierarchyRosterEntry.fromAppUser(AppUser user) {
    final safeRank = user.role.isSuperAdmin
        ? UserRole.superAdmin.defaultInUniverseTitle
        : user.rankTitle;
    return HierarchyRosterEntry(
      uid: user.uid,
      displayName: user.displayName,
      rankTitle: safeRank,
      assignedRoleId: user.assignedTarotRoleId,
      hierarchyLevel: user.hierarchyLevel,
      truthPoints: user.truthPoints,
    );
  }

  Map<String, dynamic> toFirestoreMap({Object? updatedAt}) => {
    'displayName': displayName,
    'rankTitle': rankTitle,
    'assignedRoleId': assignedRoleId,
    'hierarchyLevel': hierarchyLevel,
    'truthPoints': truthPoints,
    'updatedAt': updatedAt ?? FieldValue.serverTimestamp(),
  };

  factory HierarchyRosterEntry.fromMap(String uid, Map<String, dynamic> map) {
    final rawRank = (map['rankTitle'] as String?)?.trim() ?? 'The Seeker';
    final safeRank = rawRank == UserRole.superAdmin.secretTitle
        ? UserRole.superAdmin.defaultInUniverseTitle
        : rawRank;
    return HierarchyRosterEntry(
      uid: uid,
      displayName: ((map['displayName'] as String?) ?? 'Seeker').trim(),
      rankTitle: safeRank,
      assignedRoleId: map['assignedRoleId'] as String?,
      hierarchyLevel: ((map['hierarchyLevel'] as num?)?.toInt() ?? 1).clamp(1, 5),
      truthPoints: (map['truthPoints'] as num?)?.toInt() ?? 0,
    );
  }
}
