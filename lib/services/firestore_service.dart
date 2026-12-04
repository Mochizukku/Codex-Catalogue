import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';
import '../models/artifact.dart';
import '../models/hierarchy_roster_entry.dart';
import '../models/lore_config.dart';
import '../models/lore_entry.dart';

class FirestoreService {
  FirestoreService({
    FirebaseFirestore? firestore,
    this.onTruthPointsUpdated,
  }) : _db = firestore ?? FirebaseFirestore.instance;

  static const int _missingUserSentinel = -1;

  final FirebaseFirestore _db;
  final void Function(String userId, int newTruthPoints)? onTruthPointsUpdated;

  CollectionReference<Map<String, dynamic>> get _artifacts =>
      _db.collection('artifacts');

  Stream<LoreConfig> watchLoreConfig() => _db
      .collection('lore_config')
      .doc('catalogue_settings')
      .snapshots()
      .map((snap) => LoreConfig.fromMap(snap.data()));

  Future<void> saveFeaturedChapters(List<FeaturedChapterEntry> chapters) async {
    await _db.collection('lore_config').doc('catalogue_settings').set({
      'featuredChapters': chapters.map((c) => c.toMap()).toList(),
    }, SetOptions(merge: true));
  }

  Future<void> removeFeaturedChapter(
    ArchiveDivision division,
    String entryId,
  ) async {
    final docRef = _db.collection('lore_config').doc('catalogue_settings');
    await _db.runTransaction((tx) async {
      final snap = await tx.get(docRef);
      if (!snap.exists || snap.data() == null) return;
      final current = LoreConfig.fromMap(snap.data()).featuredChapters;
      final filtered = current
          .where((c) => !(c.division == division && c.entryId == entryId))
          .toList();
      if (filtered.length == current.length) return;
      tx.set(docRef, {
        'featuredChapters': filtered.map((c) => c.toMap()).toList(),
      }, SetOptions(merge: true));
    });
  }

  Stream<List<Artifact>> watchApprovedArtifacts() => _artifacts
      .where('status', isEqualTo: ArtifactStatus.approved.firestoreValue)
      .snapshots()
      .map((snap) {
        final list =
            snap.docs.map((d) => Artifact.fromMap(d.id, d.data())).toList()
              ..sort(
                (a, b) =>
                    (a.artifactNumber ?? 9999).compareTo(b.artifactNumber ?? 9999),
              );
        return list;
      });

  Stream<List<Artifact>> watchAuthorSubmissions(String authorId) => _artifacts
      .where('authorId', isEqualTo: authorId)
      .snapshots()
      .map((snap) {
        final list =
            snap.docs.map((d) => Artifact.fromMap(d.id, d.data())).toList()
              ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
        return list;
      });

  Stream<List<Artifact>> watchPendingArtifacts() => _watchMergedPending(
    colRef: _artifacts,
    fromMap: Artifact.fromMap,
    updatedAtOf: (a) => a.updatedAt,
  );

  Stream<List<T>> _watchMergedPending<T>({
    required CollectionReference<Map<String, dynamic>> colRef,
    required T Function(String id, Map<String, dynamic> data) fromMap,
    required DateTime Function(T item) updatedAtOf,
  }) {
    late StreamController<List<T>> controller;
    final byId = <String, T>{};
    var statusDocs = <String>{};
    var revisionDocs = <String>{};
    var hasStatus = false;

    void emit() {
      if (!hasStatus || controller.isClosed) return;
      final merged = byId.values.toList()
        ..sort((a, b) => updatedAtOf(b).compareTo(updatedAtOf(a)));
      controller.add(merged);
    }

    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subStatus;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subRev;

    controller = StreamController<List<T>>(
      onListen: () {
        subStatus = colRef
            .where('status', isEqualTo: ArtifactStatus.pending.firestoreValue)
            .snapshots()
            .listen(
          (snap) {
            hasStatus = true;
            final nextIds = snap.docs.map((d) => d.id).toSet();
            for (final removed in statusDocs.difference(nextIds)) {
              if (!revisionDocs.contains(removed)) byId.remove(removed);
            }
            statusDocs = nextIds;
            for (final d in snap.docs) {
              byId[d.id] = fromMap(d.id, d.data());
            }
            emit();
          },
          onError: controller.addError,
        );

        subRev = colRef
            .where('hasPendingRevision', isEqualTo: true)
            .snapshots()
            .listen(
          (snap) {
            final nextIds = snap.docs.map((d) => d.id).toSet();
            for (final removed in revisionDocs.difference(nextIds)) {
              if (!statusDocs.contains(removed)) byId.remove(removed);
            }
            revisionDocs = nextIds;
            for (final d in snap.docs) {
              byId[d.id] = fromMap(d.id, d.data());
            }
            emit();
          },
          onError: controller.addError,
        );
      },
      onCancel: () async {
        await subStatus?.cancel();
        await subRev?.cancel();
      },
    );

    return controller.stream;
  }

  Stream<Artifact?> watchArtifactById(String id) => _artifacts
      .doc(id)
      .snapshots()
      .map((doc) => doc.exists && doc.data() != null ? Artifact.fromMap(doc.id, doc.data()!) : null);

  Stream<List<LoreEntry>> watchApprovedLoreEntries(ArchiveDivision division) {
    final collection = division.firestoreCollection;
    if (collection == null) return Stream.value(const []);
    return _db
        .collection(collection)
        .where('status', isEqualTo: ArtifactStatus.approved.firestoreValue)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((d) => LoreEntry.fromMap(d.id, division, d.data()))
              .toList()
            ..sort((a, b) {
              final byNum = (a.resolvedNumber ?? 9999).compareTo(
                b.resolvedNumber ?? 9999,
              );
              return byNum != 0 ? byNum : a.entryCode.compareTo(b.entryCode);
            });
          return list;
        });
  }

  Stream<List<LoreEntry>> watchPendingLoreEntries(ArchiveDivision division) {
    final collection = division.firestoreCollection;
    if (collection == null) return Stream.value(const []);
    return _watchMergedPending(
      colRef: _db.collection(collection),
      fromMap: (id, data) => LoreEntry.fromMap(id, division, data),
      updatedAtOf: (e) => e.updatedAt,
    );
  }

  Stream<List<LoreEntry>> watchAuthorLoreSubmissions(
    ArchiveDivision division,
    String authorId,
  ) {
    final collection = division.firestoreCollection;
    if (collection == null) return Stream.value(const []);
    return _db
        .collection(collection)
        .where('authorId', isEqualTo: authorId)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((d) => LoreEntry.fromMap(d.id, division, d.data()))
              .toList()
            ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          return list;
        });
  }

  Future<String> saveLoreSubmission(LoreEntry entry) async {
    final collection = entry.division.firestoreCollection;
    if (collection == null) {
      throw ArgumentError('Artifacts must be saved via saveSubmission.');
    }
    final colRef = _db.collection(collection);
    final docRef = entry.id.isEmpty ? colRef.doc() : colRef.doc(entry.id);
    final updated = entry.copyWith(id: docRef.id, updatedAt: DateTime.now());
    await docRef.set(updated.toMap(), SetOptions(merge: true));
    return docRef.id;
  }

  Stream<LoreEntry?> watchLoreEntryById(ArchiveDivision division, String id) {
    final collection = division.firestoreCollection;
    if (collection == null) return Stream.value(null);
    return _db
        .collection(collection)
        .doc(id)
        .snapshots()
        .map(
          (doc) => doc.exists && doc.data() != null
              ? LoreEntry.fromMap(doc.id, division, doc.data()!)
              : null,
        );
  }

  Stream<int> watchUserVote(String artifactId, String userId) => _artifacts
      .doc(artifactId)
      .collection('votes')
      .doc(userId)
      .snapshots()
      .map((snap) => (snap.data()?['value'] as num?)?.toInt() ?? 0);

  Future<String> saveSubmission(Artifact artifact) async {
    final docRef =
        artifact.id.isEmpty ? _artifacts.doc() : _artifacts.doc(artifact.id);
    final updated = artifact.copyWith(id: docRef.id, updatedAt: DateTime.now());
    await docRef.set(updated.toMap(), SetOptions(merge: true));
    return docRef.id;
  }

  Future<int> castVote({
    required String artifactId,
    required String userId,
    required int voteValue, // 1 for upvote, -1 for downvote
  }) async {
    final artRef = _artifacts.doc(artifactId);
    final voteRef = artRef.collection('votes').doc(userId);
    final userRef = _db.collection('users').doc(userId);
    final claimRef = userRef
        .collection('tp_claims')
        .doc(CodexTruthPoints.voteArtifactClaim(artifactId));

    int? updatedTruthPoints;
    Future<int> runVoteTransaction() => _db.runTransaction((tx) async {
      updatedTruthPoints = null;
      final artSnap = await tx.get(artRef);
      if (!artSnap.exists || artSnap.data() == null) return 0;
      final voteSnap = await tx.get(voteRef);
      final claimSnap = await tx.get(claimRef);
      final userSnap = await tx.get(userRef);

      final current = Artifact.fromMap(artSnap.id, artSnap.data()!);
      final prevVote = (voteSnap.data()?['value'] as num?)?.toInt() ?? 0;
      final nextVote = prevVote == voteValue ? 0 : voteValue;

      final shouldAward = nextVote != 0 && !claimSnap.exists;
      if (shouldAward && (!userSnap.exists || userSnap.data() == null)) {
        return _missingUserSentinel;
      }

      var upvotes = current.upvotes;
      var downvotes = current.downvotes;

      if (prevVote == 1) upvotes = (upvotes - 1).clamp(0, 1 << 30);
      if (prevVote == -1) downvotes = (downvotes - 1).clamp(0, 1 << 30);
      if (nextVote == 1) upvotes += 1;
      if (nextVote == -1) downvotes += 1;

      final netRating = upvotes - downvotes;
      final visibility =
          netRating <= current.downvoteThreshold
              ? ArtifactVisibility.flagged
              : ArtifactVisibility.public;

      tx.set(voteRef, {'value': nextVote, 'updatedAt': FieldValue.serverTimestamp()});
      tx.update(artRef, {
        'upvotes': upvotes,
        'downvotes': downvotes,
        'rating': netRating,
        'visibility': visibility.firestoreValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      var awarded = 0;
      if (shouldAward) {
        awarded = CodexTruthPoints.voteArtifact;
        final currentTp =
            (userSnap.data()!['truthPoints'] as num?)?.toInt() ?? 0;
        final nextTp = currentTp + awarded;
        updatedTruthPoints = nextTp;
        tx.set(claimRef, {
          'points': awarded,
          'claimedAt': FieldValue.serverTimestamp(),
        });
        tx.update(userRef, {
          'truthPoints': nextTp,
        });
      }
      return awarded;
    });

    var result = await runVoteTransaction();
    if (result == _missingUserSentinel) {
      await _ensureUserDocExists(userId);
      final retryResult = await runVoteTransaction();
      result = retryResult < 0 ? 0 : retryResult;
    }
    if (result > 0 && updatedTruthPoints != null) {
      onTruthPointsUpdated?.call(userId, updatedTruthPoints!);
    }
    return result;
  }

  Future<void> submitPublishedArtifactRevision(Artifact revised) async {
    await _artifacts.doc(revised.id).update({
      'hasPendingRevision': true,
      'pendingRevision': revised.toRevisionPayload(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> submitPublishedLoreRevision(LoreEntry revised) async {
    final collection = revised.division.firestoreCollection;
    if (collection == null) {
      throw ArgumentError('Use submitPublishedArtifactRevision for Artifacts.');
    }
    await _db.collection(collection).doc(revised.id).update({
      'hasPendingRevision': true,
      'pendingRevision': revised.toRevisionPayload(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> rejectArtifactRevision(String artifactId) async {
    await _artifacts.doc(artifactId).update({
      'hasPendingRevision': false,
      'pendingRevision': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> rejectLoreRevision(ArchiveDivision division, String entryId) async {
    await _db.collection(division.firestoreCollection!).doc(entryId).update({
      'hasPendingRevision': false,
      'pendingRevision': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> approveArtifact({
    required Artifact artifact,
    required int artifactNumber,
    required bool isOfficialCanon,
    String? committedRawUrl,
  }) async {
    final base = artifact.withPendingRevision();
    final urls =
        committedRawUrl != null && committedRawUrl.isNotEmpty
            ? [committedRawUrl]
            : base.imageUrls;
    final approved = base.copyWith(
      artifactNumber: artifactNumber,
      isOfficialCanon: isOfficialCanon,
      imageUrls: urls,
      clearStagedImage: true,
      hasPendingRevision: false,
      clearPendingRevision: true,
      status: ArtifactStatus.approved,
      visibility: ArtifactVisibility.public,
      updatedAt: DateTime.now(),
    );
    await _artifacts.doc(artifact.id).set({
      ...approved.toMap(),
      'pendingRevision': FieldValue.delete(),
    }, SetOptions(merge: true));
  }

  Future<void> approveLoreEntry({
    required LoreEntry entry,
    required int entryNumber,
    required bool isOfficialCanon,
  }) async {
    final collection = entry.division.firestoreCollection;
    if (collection == null) {
      throw ArgumentError('Use approveArtifact for Artifacts division.');
    }
    final base = entry.withPendingRevision();
    final approved = base.copyWith(
      entryNumber: entryNumber,
      entryCode: entry.division.formatNumberCode(entryNumber),
      isOfficialCanon: isOfficialCanon,
      hasPendingRevision: false,
      clearPendingRevision: true,
      status: ArtifactStatus.approved,
      updatedAt: DateTime.now(),
    );
    await _db.collection(collection).doc(entry.id).set({
      ...approved.toMap(),
      'pendingRevision': FieldValue.delete(),
    }, SetOptions(merge: true));
  }

  Future<void> retractLoreEntry(ArchiveDivision division, String entryId) =>
      _unpublishDocAndReindex(
        collection: division.firestoreCollection!,
        docId: entryId,
        division: division,
        nextStatus: ArtifactStatus.pending,
      );

  Future<void> rejectLoreEntry(ArchiveDivision division, String entryId) =>
      _unpublishDocAndReindex(
        collection: division.firestoreCollection!,
        docId: entryId,
        division: division,
        nextStatus: ArtifactStatus.rejected,
      );

  Future<void> deleteLoreEntry(ArchiveDivision division, String entryId) =>
      _unpublishDocAndReindex(
        collection: division.firestoreCollection!,
        docId: entryId,
        division: division,
        deleteDoc: true,
      );

  Future<void> retractArtifact(String artifactId) => _unpublishDocAndReindex(
    collection: 'artifacts',
    docId: artifactId,
    nextStatus: ArtifactStatus.pending,
  );

  Future<void> rejectArtifact(String artifactId) => _unpublishDocAndReindex(
    collection: 'artifacts',
    docId: artifactId,
    nextStatus: ArtifactStatus.rejected,
  );

  Future<void> deleteArtifact(String artifactId) => _unpublishDocAndReindex(
    collection: 'artifacts',
    docId: artifactId,
    deleteDoc: true,
  );

  Future<void> _unpublishDocAndReindex({
    required String collection,
    required String docId,
    ArchiveDivision? division,
    ArtifactStatus? nextStatus,
    bool deleteDoc = false,
  }) async {
    final isLoreDivision = division != null && division != ArchiveDivision.artifacts;
    final numberField = isLoreDivision ? 'entryNumber' : 'artifactNumber';
    final colRef = _db.collection(collection);
    final docRef = colRef.doc(docId);

    final targetSnap = await docRef.get();
    final targetData = targetSnap.data();
    final targetStatus = ArtifactStatus.fromString(
      targetData?['status'] as String?,
    );
    final targetNumber = isLoreDivision && targetData != null
        ? LoreEntry.fromMap(docId, division, targetData).resolvedNumber
        : (targetData?['artifactNumber'] as num?)?.toInt();
    final wasApprovedNumbered =
        targetSnap.exists &&
        targetStatus == ArtifactStatus.approved &&
        (targetNumber ?? 0) >= 1;

    final batch = _db.batch();
    if (deleteDoc) {
      batch.delete(docRef);
    } else {
      batch.update(docRef, {
        'status': nextStatus!.firestoreValue,
        'isOfficialCanon': false,
        'hasPendingRevision': false,
        'pendingRevision': FieldValue.delete(),
        numberField: FieldValue.delete(),
        if (isLoreDivision) 'entryCode': nextStatus.firestoreValue,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    if (wasApprovedNumbered) {
      final approvedSnap = await colRef
          .where('status', isEqualTo: ArtifactStatus.approved.firestoreValue)
          .get();
      final otherDocs = approvedSnap.docs.where((d) => d.id != docId);
      final reindexUpdates = isLoreDivision
          ? LoreEntry.computeApprovedReindex(
              otherDocs.map((d) => LoreEntry.fromMap(d.id, division, d.data())),
            )
          : Artifact.computeApprovedReindex(
              otherDocs.map((d) => Artifact.fromMap(d.id, d.data())),
            );
      reindexUpdates.forEach((id, nextNumber) {
        batch.update(colRef.doc(id), {
          numberField: nextNumber,
          if (isLoreDivision) 'entryCode': division.formatNumberCode(nextNumber),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    }

    await batch.commit();
  }

  Future<void> toggleUserBookmark({
    required String userId,
    required String artifactId,
    required bool bookmark,
  }) async {
    await _db.collection('users').doc(userId).update({
      'bookmarkedArtifactIds':
          bookmark
              ? FieldValue.arrayUnion([artifactId])
              : FieldValue.arrayRemove([artifactId]),
    });
  }

  Future<void> _ensureUserDocExists(String userId) async {
    final userRef = _db.collection('users').doc(userId);
    final snap = await userRef.get();
    if (snap.exists && snap.data() != null) return;
    User? authUser;
    try {
      authUser = FirebaseAuth.instance.currentUser;
    } catch (_) {}
    final matching = authUser != null && authUser.uid == userId ? authUser : null;
    final trimmedName = matching?.displayName?.trim();
    final displayName = (trimmedName != null && trimmedName.isNotEmpty)
        ? trimmedName
        : (matching?.email?.split('@').first ?? 'Seer');
    await userRef.set(
      AppUser.newReaderFirestoreMap(
        displayName: displayName,
        email: matching?.email ?? '',
        createdAt: FieldValue.serverTimestamp(),
      ),
    );
  }

  /// Atomically awards [points] once per unique [claimKey] in `users/{uid}/tp_claims`.
  /// Returns the awarded points (0 if already claimed).
  Future<int> awardTruthPointsOnce({
    required String userId,
    required String claimKey,
    required int points,
  }) async {
    if (points <= 0 || userId.trim().isEmpty || claimKey.trim().isEmpty) {
      return 0;
    }
    final sanitizedKey = claimKey.trim().replaceAll('/', '_');
    final userRef = _db.collection('users').doc(userId);
    final claimRef = userRef.collection('tp_claims').doc(sanitizedKey);

    int? updatedTruthPoints;
    Future<int> runClaimTransaction() => _db.runTransaction((tx) async {
      updatedTruthPoints = null;
      final claimSnap = await tx.get(claimRef);
      if (claimSnap.exists) return 0;
      final userSnap = await tx.get(userRef);
      if (!userSnap.exists || userSnap.data() == null) {
        return _missingUserSentinel;
      }

      final currentTp =
          (userSnap.data()!['truthPoints'] as num?)?.toInt() ?? 0;
      final nextTp = currentTp + points;
      updatedTruthPoints = nextTp;

      tx.set(claimRef, {
        'points': points,
        'claimedAt': FieldValue.serverTimestamp(),
      });
      tx.update(userRef, {
        'truthPoints': nextTp,
      });
      return points;
    });

    var result = await runClaimTransaction();
    if (result == _missingUserSentinel) {
      await _ensureUserDocExists(userId);
      final retryResult = await runClaimTransaction();
      result = retryResult < 0 ? 0 : retryResult;
    }
    if (result > 0 && updatedTruthPoints != null) {
      onTruthPointsUpdated?.call(userId, updatedTruthPoints!);
    }
    return result;
  }

  Future<void> updateUserDisplayName({
    required String userId,
    required String displayName,
  }) async {
    final trimmed = displayName.trim();
    await _db.collection('users').doc(userId).update({
      'displayName': trimmed,
    });
    await _db
        .collection('hierarchy_roster')
        .doc(userId)
        .set({
          'displayName': trimmed,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true))
        .catchError((_) {});
  }

  Stream<List<HierarchyRosterEntry>> watchHierarchyRoster() => _db
      .collection('hierarchy_roster')
      .snapshots()
      .map((snap) {
        final entries =
            snap.docs
                .map((d) => HierarchyRosterEntry.fromMap(d.id, d.data()))
                .toList()
              ..sort((a, b) {
                final byTp = b.truthPoints.compareTo(a.truthPoints);
                if (byTp != 0) return byTp;
                return a.displayName.toLowerCase().compareTo(
                  b.displayName.toLowerCase(),
                );
              });
        return entries;
      });

  final Set<String> _syncedRosterUidsThisSession = <String>{};

  Future<void> syncHierarchyRoster(AppUser user) async {
    _syncedRosterUidsThisSession.add(user.uid);
    await _db
        .collection('hierarchy_roster')
        .doc(user.uid)
        .set(
          HierarchyRosterEntry.fromAppUser(user).toFirestoreMap(),
          SetOptions(merge: true),
        )
        .catchError((_) {
          _syncedRosterUidsThisSession.remove(user.uid);
        });
  }

  Future<void> backfillHierarchyRoster(List<AppUser> users) async {
    final pending = users
        .where((u) => _syncedRosterUidsThisSession.add(u.uid))
        .toList();
    if (pending.isEmpty) return;
    final batch = _db.batch();
    for (final user in pending) {
      batch.set(
        _db.collection('hierarchy_roster').doc(user.uid),
        HierarchyRosterEntry.fromAppUser(user).toFirestoreMap(),
        SetOptions(merge: true),
      );
    }
    await batch.commit().catchError((_) {
      for (final user in pending) {
        _syncedRosterUidsThisSession.remove(user.uid);
      }
    });
  }

  Stream<List<AppUser>> watchAllUsers() => _db.collection('users').snapshots().map((
    snap,
  ) {
    final users =
        snap.docs.map((d) => AppUser.fromMap(d.id, d.data())).toList()..sort(
          (a, b) => a.displayName.toLowerCase().compareTo(
            b.displayName.toLowerCase(),
          ),
        );
    return users;
  });

  Future<void> updateUserHierarchy({
    required AppUser actor,
    required AppUser target,
    required UserRole nextRole,
    required int? assignedLevel,
    String? customTitle,
  }) async {
    if (!actor.canAssignRole(nextRole)) {
      throw StateError(
        'Insufficient authority to assign ${nextRole.defaultInUniverseTitle}.',
      );
    }
    if ((target.role.isSuperAdmin || target.role == UserRole.admin) &&
        !actor.role.isSuperAdmin) {
      throw StateError('Only Super Admin authority may modify this member.');
    }
    if (assignedLevel != null && !actor.canAssignLevel(assignedLevel)) {
      throw StateError(
        'Insufficient authority to assign Level $assignedLevel.',
      );
    }

    final resolvedLevel = assignedLevel?.clamp(1, 5);
    final cleanTitle = customTitle?.trim();
    final safeTitle =
        cleanTitle != null &&
            cleanTitle.isNotEmpty &&
            cleanTitle != UserRole.superAdmin.secretTitle
        ? cleanTitle
        : AppUser.titleFor(
            role: nextRole,
            level: resolvedLevel ?? 1,
            vanguardBranch: target.vanguardBranch,
            authorBranch: target.authorBranch,
          );

    await _db.collection('users').doc(target.uid).update({
      'role': nextRole.firestoreValue,
      'assignedLevel': resolvedLevel,
      'inUniverseRole': safeTitle,
    });
    final updatedTarget = AppUser(
      uid: target.uid,
      displayName: target.displayName,
      email: target.email,
      role: nextRole,
      inUniverseRole: safeTitle,
      vanguardBranch: target.vanguardBranch,
      authorBranch: target.authorBranch,
      truthPoints: target.truthPoints,
      assignedLevel: resolvedLevel,
      bookmarkedArtifactIds: target.bookmarkedArtifactIds,
      createdAt: target.createdAt,
    );
    await syncHierarchyRoster(updatedTarget);
  }

  Future<void> updateUserBranch({
    required AppUser user,
    required String branch,
  }) async {
    final trimmed = branch.trim();
    final level = user.hierarchyLevel;
    final allowed = switch (level) {
      2 => AppUser.level2Branches,
      3 => AppUser.level3Branches,
      _ => const <String>[],
    };
    if (!allowed.contains(trimmed)) {
      throw ArgumentError(
        'Invalid branch "$trimmed" for hierarchy level $level.',
      );
    }

    final field = level == 3 ? 'authorBranch' : 'vanguardBranch';
    final userRef = _db.collection('users').doc(user.uid);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(userRef);
      final existing = snap.data()?[field] as String?;
      if (existing != null && allowed.contains(existing)) {
        throw StateError(
          'Your Level $level calling has already been sealed as $existing.',
        );
      }
      tx.update(userRef, {
        field: trimmed,
        'inUniverseRole': trimmed,
      });
    });
    final updatedUser = level == 3
        ? user.copyWith(authorBranch: trimmed, inUniverseRole: trimmed)
        : user.copyWith(vanguardBranch: trimmed, inUniverseRole: trimmed);
    await syncHierarchyRoster(updatedUser);
  }
}
