import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/platform/codex_app_download.dart';
import '../core/theme/codex_tokens.dart';
import '../models/app_user.dart';
import '../models/artifact.dart';
import '../models/hierarchy_roster_entry.dart';
import '../models/lore_config.dart';
import '../models/lore_entry.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/github_image_service.dart';
import '../services/vault_local_service.dart';

final firebaseReadyProvider = StateProvider<bool>((ref) => false);

final codexIsWebProvider = Provider<bool>((ref) => kIsWeb);
final codexIsStandaloneProvider = Provider<bool>(
  (ref) => !ref.watch(codexIsWebProvider),
);
final codexAutoUpdateEnabledProvider = Provider<bool>(
  (ref) =>
      ref.watch(codexIsStandaloneProvider) &&
      !WidgetsBinding.instance.runtimeType.toString().contains('Test'),
);
final appUpdateServiceProvider = Provider<CodexAppUpdateService>(
  (ref) => CodexAppUpdateService(),
);
final codexApkDownloaderProvider = Provider<bool Function()>(
  (ref) => triggerCodexApkDownload,
);

final authServiceProvider = Provider<AuthService>((ref) => AuthService());
final firestoreServiceProvider = Provider<FirestoreService>((ref) {
  final ready = ref.watch(firebaseReadyProvider);
  if (!ready) return FirestoreService();
  final auth = ref.watch(authServiceProvider);
  return FirestoreService(
    onTruthPointsUpdated: auth.notifyUserTruthPointsUpdated,
  );
});
final githubImageServiceProvider = Provider<GithubImageService>((ref) {
  final ready = ref.watch(firebaseReadyProvider);
  return GithubImageService(
    firestore: ready ? FirebaseFirestore.instance : null,
  );
});
final vaultLocalServiceProvider = Provider<VaultLocalService>(
  (ref) => VaultLocalService(),
);

final currentUserProvider = StreamProvider<AppUser?>((ref) {
  final ready = ref.watch(firebaseReadyProvider);
  if (!ready) return Stream.value(null);
  return ref.watch(authServiceProvider).watchCurrentUser();
});

final loreConfigProvider = StreamProvider<LoreConfig>((ref) {
  final ready = ref.watch(firebaseReadyProvider);
  if (!ready) return Stream.value(const LoreConfig());
  return ref.watch(firestoreServiceProvider).watchLoreConfig();
});

final approvedArtifactsProvider = StreamProvider<List<Artifact>>((ref) {
  final ready = ref.watch(firebaseReadyProvider);
  final memCached = _CatalogueCache.getMemoryArtifacts();
  if (!ready) return Stream.value(memCached ?? const []);

  return (() async* {
    final cached = memCached ?? await _CatalogueCache.loadArtifacts();
    if (cached != null) yield cached;

    await for (final items
        in ref.watch(firestoreServiceProvider).watchApprovedArtifacts()) {
      unawaited(_CatalogueCache.saveArtifacts(items));
      yield items;
    }
  })();
});

final pendingArtifactsProvider = StreamProvider<List<Artifact>>((ref) {
  final ready = ref.watch(firebaseReadyProvider);
  final user = ref.watch(currentUserProvider).valueOrNull;
  if (!ready || user == null || !user.role.isCouncil) {
    return Stream.value(const []);
  }
  return ref.watch(firestoreServiceProvider).watchPendingArtifacts();
});

final authorSubmissionsProvider = StreamProvider<List<Artifact>>((ref) {
  final ready = ref.watch(firebaseReadyProvider);
  final user = ref.watch(currentUserProvider).valueOrNull;
  if (!ready || user == null) return Stream.value(const []);
  return ref.watch(firestoreServiceProvider).watchAuthorSubmissions(user.uid);
});

final globalThemeModeProvider = StateProvider<CodexThemeMode>(
  (ref) => CodexThemeMode.dark,
);
final readerThemeOverrideProvider = StateProvider<CodexThemeMode?>(
  (ref) => null,
);
final readerBackdropEnabledProvider = StateProvider<bool>((ref) => true);
final readerFontSizeProvider = StateProvider<double>((ref) => 17.0);
final photosensitiveSafeModeProvider = StateProvider<bool>((ref) => false);
final performanceModeProvider = StateProvider<bool>((ref) => false);
final photosensitiveWarningAcknowledgedProvider = StateProvider<bool>(
  (ref) => _CatalogueCache._isTestBinding,
);

/// Persists photosensitive epilepsy Safe Mode, Performance Mode, & notice acknowledgment.
abstract final class CodexAccessibilityPrefs {
  static const _kSafeModeKey = 'codex_photosensitive_safe_mode_v1';
  static const _kPerformanceModeKey = 'codex_performance_mode_v1';
  static const _kWarningAckKey = 'codex_photosensitive_warning_ack_v1';

  static Future<void> load(WidgetRef ref) async {
    if (_CatalogueCache._isTestBinding) return;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 350),
      );
      final safeMode = prefs.getBool(_kSafeModeKey) ?? false;
      final perfMode = prefs.getBool(_kPerformanceModeKey) ?? false;
      final ack = prefs.getBool(_kWarningAckKey) ?? false;
      ref.read(photosensitiveSafeModeProvider.notifier).state = safeMode;
      ref.read(performanceModeProvider.notifier).state = perfMode;
      ref.read(photosensitiveWarningAcknowledgedProvider.notifier).state = ack;
      if (safeMode || perfMode) {
        ref.read(readerBackdropEnabledProvider.notifier).state = false;
      }
    } catch (_) {}
  }

  static Future<void> setSafeMode(WidgetRef ref, bool enabled) async {
    ref.read(photosensitiveSafeModeProvider.notifier).state = enabled;
    if (_CatalogueCache._isTestBinding) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kSafeModeKey, enabled);
    } catch (_) {}
  }

  static Future<void> setPerformanceMode(WidgetRef ref, bool enabled) async {
    ref.read(performanceModeProvider.notifier).state = enabled;
    ref.read(readerBackdropEnabledProvider.notifier).state = !enabled;
    if (_CatalogueCache._isTestBinding) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kPerformanceModeKey, enabled);
    } catch (_) {}
  }

  static Future<void> acknowledgeWarning(
    WidgetRef ref, {
    required bool enableSafeMode,
    bool? enablePerformanceMode,
  }) async {
    if (enablePerformanceMode != null) {
      await setPerformanceMode(ref, enablePerformanceMode);
    }
    await setSafeMode(ref, enableSafeMode);
    ref.read(photosensitiveWarningAcknowledgedProvider.notifier).state = true;
    if (_CatalogueCache._isTestBinding) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kWarningAckKey, true);
    } catch (_) {}
  }
}

final readerTutorialSeenProvider = StateProvider<bool>(
  (ref) => _CatalogueCache._isTestBinding,
);
final authorTutorialSeenProvider = StateProvider<bool>(
  (ref) => _CatalogueCache._isTestBinding,
);
final authorTutorialSyncedUidProvider = StateProvider<String?>(
  (ref) => _CatalogueCache._isTestBinding ? '__test__' : null,
);

/// Persists guided tutorial completion flags in SharedPreferences.
abstract final class CodexTutorialPrefs {
  static const _kReaderSeenKey = 'codex_reader_tutorial_seen_v1';
  static const _kAuthorSeenPrefix = 'codex_author_tutorial_seen_v1_';

  static bool get isTestBinding => _CatalogueCache._isTestBinding;

  static Future<void> load(WidgetRef ref) async {
    if (_CatalogueCache._isTestBinding) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      ref.read(readerTutorialSeenProvider.notifier).state =
          prefs.getBool(_kReaderSeenKey) ?? false;
    } catch (_) {}
  }

  static Future<void> syncAuthorForUser(WidgetRef ref, String? uid) async {
    if (_CatalogueCache._isTestBinding) return;
    if (uid == null || uid.isEmpty) {
      ref.read(authorTutorialSeenProvider.notifier).state = true;
      ref.read(authorTutorialSyncedUidProvider.notifier).state = null;
      return;
    }
    var seen = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      seen = prefs.getBool('$_kAuthorSeenPrefix$uid') ?? false;
    } catch (_) {}
    ref.read(authorTutorialSeenProvider.notifier).state = seen;
    ref.read(authorTutorialSyncedUidProvider.notifier).state = uid;
  }

  static Future<void> markReaderSeen(WidgetRef ref) async {
    ref.read(readerTutorialSeenProvider.notifier).state = true;
    if (_CatalogueCache._isTestBinding) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kReaderSeenKey, true);
    } catch (_) {}
  }

  static Future<void> markAuthorSeen(WidgetRef ref, {String? uid}) async {
    ref.read(authorTutorialSeenProvider.notifier).state = true;
    if (_CatalogueCache._isTestBinding || uid == null || uid.isEmpty) return;
    ref.read(authorTutorialSyncedUidProvider.notifier).state = uid;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('$_kAuthorSeenPrefix$uid', true);
    } catch (_) {}
  }
}

final selectedAnomalyClassProvider = StateProvider<String?>((ref) => null);
final selectedEraProvider = StateProvider<String?>((ref) => null);

final filteredArtifactsProvider = Provider<AsyncValue<List<Artifact>>>((ref) {
  final asyncList = ref.watch(approvedArtifactsProvider);
  final selectedClass = ref.watch(selectedAnomalyClassProvider);
  final selectedEra = ref.watch(selectedEraProvider);

  return asyncList.whenData((items) {
    final classQuery = selectedClass?.trim().toLowerCase();
    final isBaseTier =
        classQuery != null &&
        AnomalyClass.values.any((c) => c.label.toLowerCase() == classQuery);
    return items.where((a) {
      if (a.visibility == ArtifactVisibility.hidden) return false;
      final matchClass =
          classQuery == null ||
          classQuery.isEmpty ||
          (isBaseTier
              ? a.matchedBaseAnomalyClass?.label.toLowerCase() == classQuery
              : a.anomalyClassDisplay.toLowerCase() == classQuery);
      final matchEra =
          selectedEra == null ||
          a.historicalOrigin.toLowerCase() == selectedEra.toLowerCase();
      return matchClass && matchEra;
    }).toList();
  });
});

final loreDivisionEntriesProvider =
    StreamProvider.family<List<LoreEntry>, ArchiveDivision>((ref, division) {
      final ready = ref.watch(firebaseReadyProvider);
      final memCached = _CatalogueCache.getMemoryLore(division);
      if (!ready || division.firestoreCollection == null) {
        return Stream.value(memCached ?? const <LoreEntry>[]);
      }

      return (() async* {
        final cached =
            memCached ?? await _CatalogueCache.loadLoreEntries(division);
        if (cached != null) {
          yield cached;
        }

        await for (final entries
            in ref
                .watch(firestoreServiceProvider)
                .watchApprovedLoreEntries(division)) {
          unawaited(_CatalogueCache.saveLoreEntries(division, entries));
          yield entries;
        }
      })();
    });

final liveApprovedLoreEntriesProvider =
    StreamProvider.family<List<LoreEntry>, ArchiveDivision>((ref, division) {
  final ready = ref.watch(firebaseReadyProvider);
  if (!ready || division.firestoreCollection == null) {
    return Stream.value(const []);
  }
  return ref.watch(firestoreServiceProvider).watchApprovedLoreEntries(division);
});

final pendingLoreEntriesProvider =
    StreamProvider.family<List<LoreEntry>, ArchiveDivision>((ref, division) {
  final ready = ref.watch(firebaseReadyProvider);
  final user = ref.watch(currentUserProvider).valueOrNull;
  if (!ready ||
      user == null ||
      !user.role.isCouncil ||
      division.firestoreCollection == null) {
    return Stream.value(const []);
  }
  return ref.watch(firestoreServiceProvider).watchPendingLoreEntries(division);
});

final authorLoreSubmissionsProvider =
    StreamProvider.family<List<LoreEntry>, ArchiveDivision>((ref, division) {
  final ready = ref.watch(firebaseReadyProvider);
  final user = ref.watch(currentUserProvider).valueOrNull;
  if (!ready || user == null || division.firestoreCollection == null) {
    return Stream.value(const []);
  }
  return ref
      .watch(firestoreServiceProvider)
      .watchAuthorLoreSubmissions(division, user.uid);
});

final totalPendingCouncilCountProvider = Provider<int>((ref) {
  final user = ref.watch(currentUserProvider).valueOrNull;
  if (user == null || !user.role.isCouncil) return 0;
  var total = ref.watch(pendingArtifactsProvider).valueOrNull?.length ?? 0;
  for (final div in const [
    ArchiveDivision.realms,
    ArchiveDivision.groupsOfInterest,
    ArchiveDivision.entities,
  ]) {
    total += ref.watch(pendingLoreEntriesProvider(div)).valueOrNull?.length ?? 0;
  }
  return total;
});

final allUsersProvider = StreamProvider<List<AppUser>>((ref) {
  final ready = ref.watch(firebaseReadyProvider);
  final user = ref.watch(currentUserProvider).valueOrNull;
  if (!ready || user == null || !user.role.isAdmin) {
    return Stream.value(const []);
  }
  return ref.watch(firestoreServiceProvider).watchAllUsers();
});

final hierarchyRosterProvider = StreamProvider<List<HierarchyRosterEntry>>((
  ref,
) {
  final ready = ref.watch(firebaseReadyProvider);
  if (!ready) return Stream.value(const []);
  return ref.watch(firestoreServiceProvider).watchHierarchyRoster();
});

final assignedUsersForTarotRoleProvider =
    Provider.family<AsyncValue<List<HierarchyRosterEntry>>, String>((
      ref,
      roleId,
    ) {
      if (roleId == 'mystery') {
        return const AsyncData(<HierarchyRosterEntry>[]);
      }
      final user = ref.watch(currentUserProvider).valueOrNull;
      final rosterAsync = ref.watch(hierarchyRosterProvider);
      final adminAllUsers = (user != null && user.role.isAdmin)
          ? ref.watch(allUsersProvider).valueOrNull
          : null;

      List<HierarchyRosterEntry> filterAndMerge(
        List<HierarchyRosterEntry> roster,
      ) {
        final byUid = <String, HierarchyRosterEntry>{};
        for (final entry in roster) {
          if (entry.assignedRoleId == roleId) {
            byUid[entry.uid] = entry;
          }
        }
        if (adminAllUsers != null) {
          for (final member in adminAllUsers) {
            if (member.assignedTarotRoleId == roleId) {
              byUid[member.uid] = HierarchyRosterEntry.fromAppUser(member);
            } else {
              byUid.remove(member.uid);
            }
          }
        }
        if (user != null && user.assignedTarotRoleId == roleId) {
          byUid.putIfAbsent(
            user.uid,
            () => HierarchyRosterEntry.fromAppUser(user),
          );
        }
        final matched = byUid.values.toList()
          ..sort((a, b) {
            final byTp = b.truthPoints.compareTo(a.truthPoints);
            if (byTp != 0) return byTp;
            return a.displayName.toLowerCase().compareTo(
              b.displayName.toLowerCase(),
            );
          });
        return matched;
      }

      return rosterAsync.when(
        data: (roster) => AsyncData(filterAndMerge(roster)),
        loading: () {
          final fallback = filterAndMerge(const <HierarchyRosterEntry>[]);
          if (fallback.isNotEmpty) return AsyncData(fallback);
          return const AsyncLoading();
        },
        error: (_, _) => AsyncData(filterAndMerge(const <HierarchyRosterEntry>[])),
      );
    });

final archiveDivisionCountProvider =
    Provider.family<int?, ArchiveDivision>((ref, division) {
  if (division == ArchiveDivision.artifacts) {
    return ref.watch(approvedArtifactsProvider).valueOrNull
        ?.where((a) => a.visibility != ArtifactVisibility.hidden)
        .length;
  }
  return ref.watch(loreDivisionEntriesProvider(division)).valueOrNull?.length;
});

class VaultNotifier extends StateNotifier<Map<String, VaultEntry>> {
  VaultNotifier(this._service) : super(const {}) {
    refresh();
  }

  final VaultLocalService _service;

  Future<void> refresh() async {
    state = await _service.loadEntries();
  }

  Future<bool> toggleBookmark(Artifact artifact) async {
    final current = state[artifact.id]?.isBookmarked ?? false;
    final nextState = !current;
    state = await _service.setBookmark(artifact, nextState);
    return nextState;
  }

  Future<bool> toggleOffline(Artifact artifact) async {
    final current = state[artifact.id]?.isOfflineSaved ?? false;
    final nextState = !current;
    state = await _service.setOfflineSaved(artifact, nextState);
    return nextState;
  }

  Future<void> setBookmarkExplicit(Artifact artifact, bool value) async {
    state = await _service.setBookmark(artifact, value);
  }

  Future<void> setOfflineExplicit(Artifact artifact, bool value) async {
    state = await _service.setOfflineSaved(artifact, value);
  }
}

final vaultProvider =
    StateNotifierProvider<VaultNotifier, Map<String, VaultEntry>>(
      (ref) => VaultNotifier(ref.watch(vaultLocalServiceProvider)),
    );

/// Safe in-memory + SharedPreferences cache for catalogue lists so cold starts
/// and tab/route transitions hydrate immediately without blocking on Firestore.
abstract final class _CatalogueCache {
  static const _kArtifactsKey = 'codex_cached_approved_artifacts_v1';
  static String _loreKey(ArchiveDivision division) =>
      'codex_cached_lore_${division.name}_v1';

  static List<Artifact>? _memArtifacts;
  static final Map<ArchiveDivision, List<LoreEntry>> _memLore = {};

  static bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static List<Artifact>? getMemoryArtifacts() => _memArtifacts;

  static List<LoreEntry>? getMemoryLore(ArchiveDivision division) =>
      _memLore[division];

  static Future<List<Artifact>?> loadArtifacts() async {
    if (_memArtifacts != null) return _memArtifacts;
    if (_isTestBinding) return null;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 250),
      );
      final raw = prefs.getString(_kArtifactsKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .whereType<Map>()
          .map(
            (m) => Artifact.fromMap(
              (m['id'] as String?) ?? '',
              Map<String, dynamic>.from(m),
            ),
          )
          .toList();
      _memArtifacts = list;
      return list;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveArtifacts(List<Artifact> items) async {
    _memArtifacts = items;
    if (_isTestBinding) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = items.map((a) {
        final json = a.toJson();
        // Omit large inline base64 blobs from catalogue list cache.
        json.remove('stagedImageBase64');
        return json;
      }).toList();
      await prefs.setString(_kArtifactsKey, jsonEncode(payload));
    } catch (_) {
      // Ignore storage failures in restricted or test environments.
    }
  }

  static Future<List<LoreEntry>?> loadLoreEntries(
    ArchiveDivision division,
  ) async {
    final mem = _memLore[division];
    if (mem != null) return mem;
    if (_isTestBinding) return null;
    try {
      final prefs = await SharedPreferences.getInstance().timeout(
        const Duration(milliseconds: 250),
      );
      final raw = prefs.getString(_loreKey(division));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .whereType<Map>()
          .map(
            (m) => LoreEntry.fromMap(
              (m['id'] as String?) ?? '',
              division,
              Map<String, dynamic>.from(m),
            ),
          )
          .toList();
      _memLore[division] = list;
      return list;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveLoreEntries(
    ArchiveDivision division,
    List<LoreEntry> items,
  ) async {
    _memLore[division] = items;
    if (_isTestBinding) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = items.map((e) => e.toJson()).toList();
      await prefs.setString(_loreKey(division), jsonEncode(payload));
    } catch (_) {}
  }
}

@immutable
class CodexAppUpdateState {
  const CodexAppUpdateState({
    this.installedVersion = const CodexAppVersion(
      versionName: kCodexFallbackAppVersion,
      buildNumber: kCodexFallbackBuildNumber,
    ),
    this.availableRelease,
    this.checking = false,
    this.hasChecked = false,
    this.downloading = false,
    this.downloadProgress,
    this.receivedBytes = 0,
    this.totalBytes,
    this.errorMessage,
    this.lastOutcome,
    this.promptDismissedThisSession = false,
  });

  final CodexAppVersion installedVersion;
  final CodexAppRelease? availableRelease;
  final bool checking;
  final bool hasChecked;
  final bool downloading;
  final double? downloadProgress;
  final int receivedBytes;
  final int? totalBytes;
  final String? errorMessage;
  final CodexUpdateInstallOutcome? lastOutcome;
  final bool promptDismissedThisSession;

  bool get hasUpdate => availableRelease != null;

  bool get shouldShowFrontPrompt =>
      availableRelease != null && !promptDismissedThisSession;

  CodexAppUpdateState copyWith({
    CodexAppVersion? installedVersion,
    CodexAppRelease? availableRelease,
    bool clearAvailableRelease = false,
    bool? checking,
    bool? hasChecked,
    bool? downloading,
    double? downloadProgress,
    bool clearDownloadProgress = false,
    int? receivedBytes,
    int? totalBytes,
    bool clearTotalBytes = false,
    String? errorMessage,
    bool clearErrorMessage = false,
    CodexUpdateInstallOutcome? lastOutcome,
    bool clearLastOutcome = false,
    bool? promptDismissedThisSession,
  }) {
    return CodexAppUpdateState(
      installedVersion: installedVersion ?? this.installedVersion,
      availableRelease: clearAvailableRelease
          ? null
          : (availableRelease ?? this.availableRelease),
      checking: checking ?? this.checking,
      hasChecked: hasChecked ?? this.hasChecked,
      downloading: downloading ?? this.downloading,
      downloadProgress: clearDownloadProgress
          ? null
          : (downloadProgress ?? this.downloadProgress),
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: clearTotalBytes ? null : (totalBytes ?? this.totalBytes),
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      lastOutcome: clearLastOutcome ? null : (lastOutcome ?? this.lastOutcome),
      promptDismissedThisSession:
          promptDismissedThisSession ?? this.promptDismissedThisSession,
    );
  }
}

class CodexAppUpdateController extends StateNotifier<CodexAppUpdateState> {
  CodexAppUpdateController(this._service) : super(const CodexAppUpdateState());

  final CodexAppUpdateService _service;

  Future<void> checkForUpdate({bool manual = false}) async {
    if (state.checking || state.downloading) return;
    state = state.copyWith(
      checking: true,
      clearErrorMessage: true,
      clearLastOutcome: true,
    );

    try {
      final installed = await _service.getInstalledVersion();
      final release = await _service.checkForUpdate(rethrowErrors: manual);
      if (!mounted) return;
      state = state.copyWith(
        installedVersion: installed,
        availableRelease: release,
        clearAvailableRelease: release == null,
        checking: false,
        hasChecked: true,
        promptDismissedThisSession:
            manual ? false : state.promptDismissedThisSession,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        checking: false,
        hasChecked: true,
        errorMessage: manual ? 'Could not check updates: $e' : null,
      );
    }
  }

  void dismissFrontPrompt() {
    state = state.copyWith(promptDismissedThisSession: true);
  }

  Future<CodexUpdateInstallResult?> downloadAndInstall() async {
    final release = state.availableRelease;
    if (release == null || state.downloading) return null;

    state = state.copyWith(
      downloading: true,
      downloadProgress: 0.0,
      receivedBytes: 0,
      totalBytes: release.assetSizeBytes,
      clearErrorMessage: true,
      clearLastOutcome: true,
    );

    final result = await _service.downloadAndInstallUpdate(
      release,
      onProgress: (progress, received, total) {
        if (!mounted) return;
        state = state.copyWith(
          downloadProgress: progress,
          receivedBytes: received,
          totalBytes: total ?? release.assetSizeBytes,
        );
      },
    );

    if (!mounted) return result;
    state = state.copyWith(
      downloading: false,
      clearDownloadProgress: !result.succeeded,
      downloadProgress: result.succeeded ? 1.0 : null,
      lastOutcome: result.outcome,
      errorMessage: result.errorMessage,
      clearErrorMessage: result.succeeded,
    );
    return result;
  }

  Future<bool> openReleasePage() async {
    final url =
        state.availableRelease?.releasePageUrl ?? kCodexGithubReleasesPageUrl;
    return _service.openExternalUrl(url);
  }
}

final codexAppUpdateProvider =
    StateNotifierProvider<CodexAppUpdateController, CodexAppUpdateState>(
      (ref) => CodexAppUpdateController(ref.watch(appUpdateServiceProvider)),
    );

