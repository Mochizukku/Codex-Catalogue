import 'package:codex_catalouge/core/theme/codex_tokens.dart';
import 'package:codex_catalouge/models/artifact.dart';
import 'package:codex_catalouge/models/codex_backdrop_style.dart';
import 'package:codex_catalouge/models/lore_entry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('CodexBackdropStyle serialization & presets', () {
    test('default style reports isCustomized == false', () {
      const style = CodexBackdropStyle();
      expect(style.isCustomized, isFalse);
      expect(style.preset, CodexBackdropPreset.defaultCodex);
      expect(style.effect, CodexBackdropEffect.none);
    });

    test('presets hydrate distinct colors, effects, and round-trip via toMap/tryFromMap', () {
      for (final preset in CodexBackdropPreset.values) {
        if (preset == CodexBackdropPreset.defaultCodex) continue;
        final style = CodexBackdropStyle.fromPreset(preset);
        expect(style.isCustomized, isTrue);

        final parsed = CodexBackdropStyle.tryFromMap(style.toJson());
        expect(parsed, equals(style));
      }
    });

    test('tryFromMap clamps out-of-range numeric values and handles invalid hex', () {
      final parsed = CodexBackdropStyle.tryFromMap({
        'preset': 'custom',
        'fillMode': 'radial_aura',
        'primaryColorHex': 'not_a_color',
        'secondaryColorHex': '#12ab34',
        'accentColorHex': 'Gold',
        'cardBorderColorHex': '#AA5511',
        'cardGlowColorHex': '#FF00AA',
        'gradientAngleDeg': 999,
        'vignetteIntensity': -2,
        'mistIntensity': 5,
        'effect': 'embers',
        'effectSpeed': 10.0,
        'effectDensity': -1.0,
        'cardOpacity': -0.5,
        'cardBorderOpacity': 2.0,
      });

      expect(parsed, isNotNull);
      expect(parsed!.primaryColorHex, isNull);
      expect(parsed.secondaryColorHex, '#12AB34');
      expect(parsed.accentColorHex, '#D2A94C');
      expect(parsed.cardBorderColorHex, '#AA5511');
      expect(parsed.cardGlowColorHex, '#FF00AA');
      expect(parsed.gradientAngleDeg, 360.0);
      expect(parsed.vignetteIntensity, 0.0);
      expect(parsed.mistIntensity, 1.0);
      expect(parsed.effect, CodexBackdropEffect.embers);
      expect(parsed.effectSpeed, 2.0);
      expect(parsed.effectDensity, 0.1);
      expect(parsed.cardOpacity, 0.0);
      expect(parsed.cardBorderOpacity, 1.0);
    });

    test('resolvePalette adapts box surface and text cleanly for all-black void', () {
      const voidStyle = CodexBackdropStyle(
        preset: CodexBackdropPreset.custom,
        fillMode: CodexBackdropFillMode.solid,
        primaryColorHex: '#000000',
        secondaryColorHex: '#000000',
        cardSurfaceColorHex: '#050507',
        cardBorderColorHex: '#2A2A32',
        cardAccentColorHex: '#C8CDD6',
        cardOpacity: 0.75,
        cardBorderOpacity: 0.4,
      );

      final resolved = voidStyle.resolvePalette(CodexPalette.dark);
      expect(resolved.background, const Color(0xFF000000));
      expect(resolved.surface, const Color(0xFF050507));
      expect(resolved.accent, const Color(0xFFC8CDD6));
      expect(resolved.border.a, closeTo(0.4, 0.02));
      expect(resolved.pillSurface.r, lessThan(0.2));

      // Even without explicit cardSurfaceColorHex, pure black backdrop avoids brown fallback.
      const autoVoid = CodexBackdropStyle(
        preset: CodexBackdropPreset.custom,
        fillMode: CodexBackdropFillMode.solid,
        primaryColorHex: '#000000',
        secondaryColorHex: '#000000',
      );
      final autoResolved = autoVoid.resolvePalette(CodexPalette.dark);
      expect(autoResolved.surface, isNot(CodexPalette.dark.surface));
      expect(autoResolved.surface.computeLuminance(), lessThan(0.01));

      // Pure black accent/text chosen on an all-black card is lifted for legibility.
      const blackOnBlack = CodexBackdropStyle(
        preset: CodexBackdropPreset.custom,
        fillMode: CodexBackdropFillMode.solid,
        primaryColorHex: '#000000',
        secondaryColorHex: '#000000',
        accentColorHex: '#000000',
        cardSurfaceColorHex: '#050507',
        cardAccentColorHex: '#000000',
        cardTextColorHex: '#050505',
      );
      final legible = blackOnBlack.resolvePalette(CodexPalette.dark);
      expect(legible.accent.computeLuminance(), greaterThan(0.2));
      expect(legible.textPrimary.computeLuminance(), greaterThan(0.2));
    });
  });

  group('Artifact & LoreEntry backdropStyle integration', () {
    test('Artifact serializes backdropStyle and applies/clears via pendingRevision', () {
      final crimson = CodexBackdropStyle.fromPreset(
        CodexBackdropPreset.crimsonCrypt,
      );
      final base = Artifact(
        id: 'art_bg_1',
        title: 'Ember Relic',
        anomalyClass: AnomalyClass.dangerous,
        historicalOrigin: 'Ash Wastes',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Still warm.',
        clairvoyanceName: 'Scribe',
        chapterContent: 'Body',
        backdropStyle: crimson,
        authorId: 'u1',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026, 4, 1),
      );

      final map = base.toMap();
      final hydrated = Artifact.fromMap('art_bg_1', map);
      expect(hydrated.backdropStyle, equals(crimson));

      final astral = CodexBackdropStyle.fromPreset(
        CodexBackdropPreset.astralObservatory,
      );
      final revised = hydrated.copyWith(backdropStyle: astral);
      final withPending = hydrated.copyWith(
        hasPendingRevision: true,
        pendingRevision: revised.toRevisionPayload(),
      );
      expect(
        withPending.withPendingRevision().backdropStyle,
        equals(astral),
      );

      final resetPayload = hydrated
          .copyWith(clearBackdropStyle: true)
          .toRevisionPayload();
      final clearedPending = hydrated.copyWith(
        hasPendingRevision: true,
        pendingRevision: resetPayload,
      );
      expect(clearedPending.withPendingRevision().backdropStyle, isNull);
    });

    test('LoreEntry serializes backdropStyle and overlays pendingRevision cleanly', () {
      final voidStyle = CodexBackdropStyle.fromPreset(
        CodexBackdropPreset.abyssalVoid,
      );
      final entry = LoreEntry(
        id: 'lore_bg_1',
        division: ArchiveDivision.realms,
        entryCode: 'RLM-0001',
        title: 'The Hollow Spire',
        classification: 'Abyssal',
        originOrDomain: 'Outer Rim',
        summary: 'A vertical abyss.',
        dossierContent: 'Echoes endlessly.',
        backdropStyle: voidStyle,
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026, 4, 1),
      );

      final roundTrip = LoreEntry.fromMap(
        'lore_bg_1',
        ArchiveDivision.realms,
        entry.toMap(),
      );
      expect(roundTrip.backdropStyle, equals(voidStyle));

      final verdant = CodexBackdropStyle.fromPreset(
        CodexBackdropPreset.verdantRuins,
      );
      final pending = roundTrip.copyWith(
        hasPendingRevision: true,
        pendingRevision: roundTrip
            .copyWith(backdropStyle: verdant)
            .toRevisionPayload(),
      );
      expect(pending.withPendingRevision().backdropStyle, equals(verdant));
    });
  });
}
