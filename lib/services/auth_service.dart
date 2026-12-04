import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';
import '../models/hierarchy_roster_entry.dart';

class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  static const _retryDelays = <Duration>[
    Duration(milliseconds: 250),
    Duration(milliseconds: 500),
    Duration(milliseconds: 1000),
    Duration(milliseconds: 2000),
    Duration(milliseconds: 4000),
  ];

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final Set<String> _ensuredProfiles = <String>{};
  final Set<String> _pendingSignUpUids = <String>{};
  final Map<String, Future<void>> _inFlightEnsures = <String, Future<void>>{};
  final Map<String, String> _lastRosterSignatureByUid = <String, String>{};
  final _tpUpdateController =
      StreamController<({String uid, int truthPoints})>.broadcast();

  void _syncPublicRoster(AppUser user) {
    final sig =
        '${user.displayName}|${user.rankTitle}|${user.assignedTarotRoleId}|${user.hierarchyLevel}|${user.truthPoints}';
    if (_lastRosterSignatureByUid[user.uid] == sig) return;
    _lastRosterSignatureByUid[user.uid] = sig;
    unawaited(
      _firestore
          .collection('hierarchy_roster')
          .doc(user.uid)
          .set(
            HierarchyRosterEntry.fromAppUser(user).toFirestoreMap(),
            SetOptions(merge: true),
          )
          .catchError((_) {
            _lastRosterSignatureByUid.remove(user.uid);
          }),
    );
  }

  User? get currentFirebaseUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Pushes a confirmed Truth Points update into active [watchCurrentUser]
  /// listeners immediately so UI badges update live even if Web Firestore
  /// snapshot delivery lags or reconnects.
  void notifyUserTruthPointsUpdated(String userId, int newTruthPoints) {
    if (!_tpUpdateController.isClosed) {
      _tpUpdateController.add((uid: userId, truthPoints: newTruthPoints));
    }
  }

  Future<void> _ensureUserProfile(User user) {
    final existing = _inFlightEnsures[user.uid];
    if (existing != null) return existing;

    final future = () async {
      final docRef = _firestore.collection('users').doc(user.uid);
      final snap = await docRef.get();
      if (snap.exists && snap.data() != null) return;
      final trimmedName = user.displayName?.trim();
      final fallbackName = (trimmedName != null && trimmedName.isNotEmpty)
          ? trimmedName
          : (user.email?.split('@').first ?? 'Seer');
      await docRef.set(
        AppUser.newReaderFirestoreMap(
          displayName: fallbackName,
          email: user.email ?? '',
          createdAt: FieldValue.serverTimestamp(),
        ),
      );
    }();

    _inFlightEnsures[user.uid] = future;
    return future.whenComplete(() => _inFlightEnsures.remove(user.uid));
  }

  Stream<AppUser?> _watchUserProfileWithRetry(User user) {
    late final StreamController<AppUser?> controller;
    StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? docSub;
    StreamSubscription<({String uid, int truthPoints})>? tpSub;
    Timer? retryTimer;
    var cancelled = false;
    var retryAttempt = 0;
    AppUser? latestEmitted;

    void emitUser(AppUser next) {
      if (cancelled || controller.isClosed) return;
      latestEmitted = next;
      _syncPublicRoster(next);
      controller.add(next);
    }

    Future<void> fetchLatestProfile() async {
      try {
        final snap = await _firestore.collection('users').doc(user.uid).get();
        if (cancelled || controller.isClosed) return;
        if (snap.exists && snap.data() != null) {
          _ensuredProfiles.add(user.uid);
          emitUser(AppUser.fromMap(user.uid, snap.data()!));
        }
      } catch (e) {
        debugPrint('AuthService profile refresh failed: $e');
      }
    }

    late void Function() subscribe;

    void scheduleRetry() {
      if (cancelled || controller.isClosed) return;
      retryTimer?.cancel();
      final delay =
          _retryDelays[retryAttempt.clamp(0, _retryDelays.length - 1)];
      if (retryAttempt < _retryDelays.length - 1) retryAttempt++;
      retryTimer = Timer(delay, () {
        retryTimer = null;
        if (!cancelled && !controller.isClosed) subscribe();
      });
    }

    subscribe = () {
      docSub?.cancel();
      docSub = _firestore
          .collection('users')
          .doc(user.uid)
          .snapshots()
          .listen(
            (doc) {
              retryAttempt = 0;
              if (!doc.exists || doc.data() == null) {
                if (!_pendingSignUpUids.contains(user.uid) &&
                    _ensuredProfiles.add(user.uid)) {
                  unawaited(
                    _ensureUserProfile(user).catchError((_) {
                      _ensuredProfiles.remove(user.uid);
                    }),
                  );
                }
                emitUser(
                  AppUser(
                    uid: user.uid,
                    displayName:
                        user.displayName ??
                        user.email?.split('@').first ??
                        'Seer',
                    email: user.email ?? '',
                    createdAt: DateTime.now(),
                  ),
                );
                return;
              }
              _ensuredProfiles.add(user.uid);
              emitUser(AppUser.fromMap(user.uid, doc.data()!));
            },
            onError: (Object error, StackTrace stackTrace) {
              docSub?.cancel();
              docSub = null;
              debugPrint('AuthService watchCurrentUser error: $error');
              scheduleRetry();
            },
            onDone: () {
              docSub = null;
              if (!cancelled && !controller.isClosed && retryTimer == null) {
                scheduleRetry();
              }
            },
          );
    };

    controller = StreamController<AppUser?>(
      onListen: () {
        subscribe();
        tpSub = _tpUpdateController.stream.listen((event) {
          if (event.uid != user.uid || cancelled || controller.isClosed) return;
          if (latestEmitted != null) {
            if (event.truthPoints > latestEmitted!.truthPoints) {
              emitUser(latestEmitted!.copyWith(truthPoints: event.truthPoints));
            }
          } else {
            unawaited(fetchLatestProfile());
          }
        });
      },
      onCancel: () {
        cancelled = true;
        retryTimer?.cancel();
        retryTimer = null;
        docSub?.cancel();
        docSub = null;
        tpSub?.cancel();
        tpSub = null;
      },
    );

    return controller.stream;
  }

  Stream<AppUser?> watchCurrentUser() => _auth
      .authStateChanges()
      .distinct((prev, next) => prev?.uid == next?.uid)
      .asyncExpand((user) {
        if (user == null) return Stream.value(null);
        return _watchUserProfileWithRetry(user);
      });

  Future<AppUser> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedName = displayName.trim();
    final cred = await _auth.createUserWithEmailAndPassword(
      email: trimmedEmail,
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw StateError('Registration did not return a Firebase user.');
    }

    _pendingSignUpUids.add(user.uid);
    // Roll back the Auth user if writing the Firestore profile fails so retries
    // do not get stuck behind email-already-in-use without a users/{uid} doc.
    try {
      await Future.wait([
        user.updateDisplayName(trimmedName),
        _firestore
            .collection('users')
            .doc(user.uid)
            .set(
              AppUser.newReaderFirestoreMap(
                displayName: trimmedName,
                email: trimmedEmail,
                createdAt: FieldValue.serverTimestamp(),
              ),
            ),
      ]);
      _ensuredProfiles.add(user.uid);
    } catch (_) {
      try {
        await user.delete();
      } catch (_) {
        try {
          await _auth.signOut();
        } catch (_) {}
      }
      rethrow;
    } finally {
      _pendingSignUpUids.remove(user.uid);
    }

    final createdUser = AppUser(
      uid: user.uid,
      displayName: trimmedName,
      email: trimmedEmail,
      role: UserRole.reader,
      inUniverseRole: UserRole.reader.defaultInUniverseTitle,
      createdAt: DateTime.now(),
    );
    _syncPublicRoster(createdUser);
    return createdUser;
  }

  /// Maps Firebase exceptions into concise user-facing error messages.
  static String formatAuthError(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'email-already-in-use' =>
          'An account with this email already exists. Try signing in instead.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' =>
          'Password is too weak. Use at least 6 characters.',
        'operation-not-allowed' =>
          'Email/Password sign-up is not enabled in Firebase.',
        'network-request-failed' =>
          'Network error. Check your connection and try again.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'Invalid email or password.',
        'too-many-requests' =>
          'Too many attempts. Please wait a moment and try again.',
        'user-disabled' => 'This account has been disabled.',
        _ => error.message ?? 'Authentication failed (${error.code}).',
      };
    }
    if (error is FirebaseException) {
      if (error.code == 'no-app') {
        return 'Firebase is not configured yet. Follow SETUP.md to link your project.';
      }
      return error.message ?? 'Firebase error (${error.code}).';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user != null) {
      await _ensureUserProfile(user);
    }
  }

  Future<void> updateDisplayName(String displayName) async {
    final user = _auth.currentUser;
    if (user != null) {
      await user.updateDisplayName(displayName.trim());
    }
  }

  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    await _auth.signOut();
    if (uid != null) _ensuredProfiles.remove(uid);
  }
}
