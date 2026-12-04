import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../../features/auth/the_mark_ritual_overlay.dart';
import '../../features/landing/arcane_backdrop.dart';
import '../../features/landing/ethereal_mist_overlay.dart';
import '../../models/lore_entry.dart';
import '../../providers/codex_providers.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_backdrop_painters.dart';
import '../../widgets/codex_page_transition.dart';
import '../../widgets/floating_runes_overlay.dart';
import '../theme/codex_theme.dart';
import '../theme/codex_tokens.dart';

typedef PreloadProgressCallback = void Function(double progress, String label);

/// Coordinates preloading of typography, image assets, GPU animation caches,
/// and initial auth/vault/catalogue state before revealing the entry UI.
abstract final class CodexPreloader {
  static const _networkTimeout = Duration(milliseconds: 1800);

  static bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  static Future<void> run(
    BuildContext context,
    WidgetRef ref, {
    required PreloadProgressCallback onProgress,
  }) async {
    final palette = context.codex;
    final violet = AnomalyClass.cursed.color;
    final isTest = _isTestBinding;

    await CodexAccessibilityPrefs.load(ref);
    await CodexTutorialPrefs.load(ref);
    if (!context.mounted) return;

    onProgress(0.15, 'Attuning arcane typography...');
    _touchTypography(palette);
    CodexTheme.warmUpAll();
    if (!isTest) {
      try {
        await GoogleFonts.pendingFonts().timeout(_networkTimeout);
      } catch (_) {
        // Offline environments fall back cleanly to bundled/system fonts.
      }
    }

    if (!context.mounted) return;
    onProgress(0.38, 'Caching Codex emblem...');
    if (!isTest) {
      try {
        await precacheImage(
          const AssetImage('assets/images/codexlogo.png'),
          context,
        );
      } catch (_) {}
    }

    await Future<void>.delayed(Duration.zero);
    if (!context.mounted) return;
    onProgress(0.62, 'Inscribing ambient seals...');
    MistSpriteCache.warmUp();
    RuneAuraSpriteCache.warmUp(palette.accent, violet);
    ArcaneSealCache.warmUp(palette, violet);
    PageTransitionCache.warmUp(palette);

    await Future<void>.delayed(Duration.zero);
    if (!context.mounted) return;
    onProgress(0.86, 'Synchronizing Sanctum state...');
    await _warmInitialData(ref, isTest: isTest);

    onProgress(1.0, 'Sanctum ready');
  }

  static void _touchTypography(CodexPalette p) {
    CodexTypography.warmUp();
    CodexTypography.screenTitle(p.textPrimary);
    CodexTypography.dossierTitle(p.accent);
    CodexTypography.cardTitle(p.textPrimary);
    CodexTypography.transcript(p.textPrimary);
    CodexTypography.body(p.textPrimary);
    CodexTypography.button(p.onAccent);
    GoogleFonts.jetBrainsMono();
    GoogleFonts.caveat();
  }

  static Future<void> _warmInitialData(
    WidgetRef ref, {
    required bool isTest,
  }) async {
    if (!isTest) {
      try {
        await ref.read(vaultProvider.notifier).refresh();
      } catch (e) {
        debugPrint('Preload vault error: $e');
      }
    }

    final firebaseReady = ref.read(firebaseReadyProvider);
    try {
      await ref
          .read(currentUserProvider.future)
          .timeout(
            firebaseReady
                ? _networkTimeout
                : const Duration(milliseconds: 250),
          );
    } catch (_) {}

    if (!firebaseReady) return;

    await Future.wait([
      ref
          .read(approvedArtifactsProvider.future)
          .timeout(_networkTimeout)
          .then((_) {}, onError: (_) {}),
      ref
          .read(loreDivisionEntriesProvider(ArchiveDivision.realms).future)
          .timeout(_networkTimeout)
          .then((_) {}, onError: (_) {}),
      ref
          .read(loreDivisionEntriesProvider(ArchiveDivision.groupsOfInterest).future)
          .timeout(_networkTimeout)
          .then((_) {}, onError: (_) {}),
      ref
          .read(loreDivisionEntriesProvider(ArchiveDivision.entities).future)
          .timeout(_networkTimeout)
          .then((_) {}, onError: (_) {}),
      ref
          .read(loreConfigProvider.future)
          .timeout(_networkTimeout)
          .then((_) {}, onError: (_) {}),
    ]);
  }

  /// Clears all persistent GPU animation & shader caches (used on hot reload,
  /// memory pressure, or tests).
  static void clearAnimationCaches() {
    MistSpriteCache.clear();
    RuneAuraSpriteCache.clear();
    ArcaneSealCache.clear();
    RitualAnimationCache.clear();
    PageTransitionCache.clear();
    clearAmbientShaderCache();
    CustomBaseBackdropPainter.clearShaderCache();
  }
}
