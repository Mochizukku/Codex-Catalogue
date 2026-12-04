import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/markup/codex_markup.dart';
import '../../models/app_user.dart';
import '../../models/artifact.dart';
import '../../models/lore_entry.dart';
import '../../providers/codex_providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_reading_portal.dart';
import '../reader/reader_screen.dart';
import 'lore_entry_detail_screen.dart';

Future<void> navigateToCodexLog(
  BuildContext context,
  WidgetRef ref,
  CodexLogLink link,
) async {
  final user = ref.read(currentUserProvider).valueOrNull;
  final firebaseReady = ref.read(firebaseReadyProvider);

  if (link.division == ArchiveDivision.artifacts) {
    final cached = ref.read(approvedArtifactsProvider).valueOrNull ?? const [];
    Artifact? target = cached.cast<Artifact?>().firstWhere(
      (a) => a?.id == link.entryId,
      orElse: () => null,
    );

    if (target == null && firebaseReady) {
      try {
        target = await ref
            .read(firestoreServiceProvider)
            .watchArtifactById(link.entryId)
            .first
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }

    if (!context.mounted) return;
    if (target == null) {
      showCodexToast(context, 'Referenced artifact log is sealed or unavailable.');
      return;
    }

    if (user != null && firebaseReady) {
      _claimOpenTruthPoints(
        context,
        ref,
        userId: user.uid,
        claimKey: CodexTruthPoints.artifactOpenClaim(target.id),
      );
    }
    final resolvedTarget = target;
    await Navigator.of(context, rootNavigator: true).push(
      buildCodexReadingRoute(
        metadata: CodexReadingPortalMetadata.fromArtifact(resolvedTarget),
        builder: (_) => ReaderScreen(artifact: resolvedTarget),
      ),
    );
    return;
  }

  var cachedLore =
      ref.read(loreDivisionEntriesProvider(link.division)).valueOrNull;
  if (cachedLore == null) {
    try {
      cachedLore = await ref
          .read(loreDivisionEntriesProvider(link.division).future)
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      cachedLore = const <LoreEntry>[];
    }
  }
  LoreEntry? loreTarget = cachedLore.cast<LoreEntry?>().firstWhere(
    (e) => e?.id == link.entryId,
    orElse: () => null,
  );

  if (loreTarget == null && firebaseReady) {
    try {
      loreTarget = await ref
          .read(firestoreServiceProvider)
          .watchLoreEntryById(link.division, link.entryId)
          .first
          .timeout(const Duration(seconds: 4));
    } catch (_) {}
  }

  if (!context.mounted) return;
  if (loreTarget == null) {
    showCodexToast(
      context,
      'Referenced ${link.division.label.toLowerCase()} log is sealed or unavailable.',
    );
    return;
  }

  if (user != null && firebaseReady) {
    _claimOpenTruthPoints(
      context,
      ref,
      userId: user.uid,
      claimKey: CodexTruthPoints.loreOpenClaim(
        link.division,
        loreTarget.id,
      ),
    );
  }
  final resolvedLore = loreTarget;
  await Navigator.of(context, rootNavigator: true).push(
    buildCodexReadingRoute(
      metadata: CodexReadingPortalMetadata.fromLoreEntry(resolvedLore),
      builder: (_) => LoreEntryDetailScreen(entry: resolvedLore),
    ),
  );
}

void _claimOpenTruthPoints(
  BuildContext context,
  WidgetRef ref, {
  required String userId,
  required String claimKey,
}) {
  unawaited(
    ref
        .read(firestoreServiceProvider)
        .awardTruthPointsOnce(
          userId: userId,
          claimKey: claimKey,
          points: CodexTruthPoints.storyOpen,
        )
        .then((awarded) {
          if (awarded > 0 && context.mounted) {
            showCodexToast(
              context,
              '✦ +$awarded Truth Points · Log opened',
            );
          }
        })
        .catchError((Object e) {
          debugPrint('TP open claim failed: $e');
          if (context.mounted) {
            showCodexToast(context, AuthService.formatAuthError(e));
          }
        }),
  );
}

/// Tracks dwell time and scroll position on a reading screen so Truth Points
/// for finishing a log are awarded only after reaching the end of the text.
class CodexReadCompletionTracker {
  CodexReadCompletionTracker({
    required this.scrollController,
    required this.onCompleted,
    this.minDwell = const Duration(seconds: 4),
    this.bottomTolerance = 80.0,
    this.shortContentThreshold = 48.0,
  });

  final ScrollController scrollController;
  final FutureOr<bool> Function() onCompleted;
  final Duration minDwell;
  final double bottomTolerance;
  final double shortContentThreshold;

  Timer? _dwellTimer;
  bool _started = false;
  bool _dwellSatisfied = false;
  bool _inFlight = false;
  bool _completed = false;
  bool _disposed = false;

  void start() {
    if (_started || _disposed) return;
    _started = true;
    scrollController.addListener(_check);
    _dwellTimer = Timer(minDwell, () {
      _dwellSatisfied = true;
      _check();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  void _check() {
    if (_disposed || _completed || _inFlight || !_dwellSatisfied) return;
    if (!scrollController.hasClients) return;
    final pos = scrollController.position;
    final fitsOnScreen = pos.maxScrollExtent <= shortContentThreshold;
    final reachedBottom = pos.pixels >= pos.maxScrollExtent - bottomTolerance;
    if (fitsOnScreen || reachedBottom) {
      unawaited(_runCompletion());
    }
  }

  Future<void> _runCompletion() async {
    _inFlight = true;
    try {
      final ok = await onCompleted();
      if (!_disposed && ok) {
        _completed = true;
      }
    } catch (_) {
      // Leave _completed false so a subsequent scroll/retry can succeed.
    } finally {
      _inFlight = false;
    }
  }

  void dispose() {
    _disposed = true;
    _dwellTimer?.cancel();
    scrollController.removeListener(_check);
  }
}
