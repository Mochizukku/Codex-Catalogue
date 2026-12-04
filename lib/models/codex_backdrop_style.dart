import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../core/markup/codex_markup.dart';
import '../core/theme/codex_tokens.dart';

enum CodexBackdropPreset {
  defaultCodex('default', 'Default Codex'),
  abyssalVoid('abyssal_void', 'Abyssal Void'),
  crimsonCrypt('crimson_crypt', 'Crimson Crypt'),
  gildedSanctuary('gilded_sanctuary', 'Gilded Sanctuary'),
  verdantRuins('verdant_ruins', 'Verdant Ruins'),
  astralObservatory('astral_observatory', 'Astral Observatory'),
  stormTempest('storm_tempest', 'Storm Tempest'),
  parchmentScriptorium('parchment_scriptorium', 'Scriptorium'),
  custom('custom', 'Custom');

  const CodexBackdropPreset(this.key, this.label);
  final String key;
  final String label;

  static CodexBackdropPreset fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final p in values) {
      if (p.key == normalized) return p;
    }
    return CodexBackdropPreset.defaultCodex;
  }
}

enum CodexBackdropFillMode {
  solid('solid', 'Solid'),
  linearGradient('linear_gradient', 'Linear Gradient'),
  radialAura('radial_aura', 'Radial Aura'),
  vignette('vignette', 'Vignette');

  const CodexBackdropFillMode(this.key, this.label);
  final String key;
  final String label;

  static CodexBackdropFillMode fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final m in values) {
      if (m.key == normalized) return m;
    }
    return CodexBackdropFillMode.linearGradient;
  }
}

enum CodexBackdropEffect {
  none('none', 'None'),
  auroraMist('aurora_mist', 'Aurora Mist'),
  embers('embers', 'Embers'),
  dustMotes('dust_motes', 'Dust Motes'),
  starfield('starfield', 'Starfield'),
  rain('rain', 'Rain'),
  vignettePulse('vignette_pulse', 'Pulse'),
  runicRings('runic_rings', 'Runic Rings'),
  voidRipples('void_ripples', 'Void Ripples');

  const CodexBackdropEffect(this.key, this.label);
  final String key;
  final String label;

  static CodexBackdropEffect fromKey(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final e in values) {
      if (e.key == normalized) return e;
    }
    return CodexBackdropEffect.none;
  }
}

@immutable
class CodexBackdropStyle {
  const CodexBackdropStyle({
    this.preset = CodexBackdropPreset.defaultCodex,
    this.fillMode = CodexBackdropFillMode.linearGradient,
    this.primaryColorHex,
    this.secondaryColorHex,
    this.accentColorHex,
    this.cardSurfaceColorHex,
    this.cardBorderColorHex,
    this.cardGlowColorHex,
    this.cardAccentColorHex,
    this.cardTextColorHex,
    this.gradientAngleDeg = 135.0,
    this.vignetteIntensity = 0.35,
    this.mistIntensity = 0.45,
    this.effect = CodexBackdropEffect.none,
    this.effectSpeed = 1.0,
    this.effectDensity = 0.6,
    this.cardOpacity = 0.86,
    this.cardBorderOpacity = 1.0,
  });

  final CodexBackdropPreset preset;
  final CodexBackdropFillMode fillMode;
  final String? primaryColorHex;
  final String? secondaryColorHex;
  final String? accentColorHex;
  final String? cardSurfaceColorHex;
  final String? cardBorderColorHex;
  final String? cardGlowColorHex;
  final String? cardAccentColorHex;
  final String? cardTextColorHex;
  final double gradientAngleDeg;
  final double vignetteIntensity;
  final double mistIntensity;
  final CodexBackdropEffect effect;
  final double effectSpeed;
  final double effectDensity;
  final double cardOpacity;
  final double cardBorderOpacity;

  Color? get primaryColor => _parseHex(primaryColorHex);
  Color? get secondaryColor => _parseHex(secondaryColorHex);
  Color? get accentColor => _parseHex(accentColorHex);
  Color? get cardSurfaceColor => _parseHex(cardSurfaceColorHex);
  Color? get cardBorderColor => _parseHex(cardBorderColorHex);
  Color? get cardGlowColor => _parseHex(cardGlowColorHex);
  Color? get cardAccentColor => _parseHex(cardAccentColorHex);
  Color? get cardTextColor => _parseHex(cardTextColorHex);

  bool get isCustomized =>
      preset != CodexBackdropPreset.defaultCodex ||
      effect != CodexBackdropEffect.none ||
      primaryColorHex != null ||
      secondaryColorHex != null ||
      accentColorHex != null ||
      cardSurfaceColorHex != null ||
      cardBorderColorHex != null ||
      cardGlowColorHex != null ||
      cardAccentColorHex != null ||
      cardTextColorHex != null ||
      (cardOpacity - 0.86).abs() > 0.01 ||
      (cardBorderOpacity - 1.0).abs() > 0.01;

  /// Resolves a cohesive [CodexPalette] for reading boxes, pills, headings,
  /// and prose so customized surroundings never clash with default brown cards.
  CodexPalette resolvePalette(CodexPalette base) {
    final bg = primaryColor ?? base.background;
    final derivedSurface = () {
      if (cardSurfaceColor != null) return cardSurfaceColor!;
      if (primaryColor != null) {
        final lum = bg.computeLuminance();
        if (lum < 0.02) {
          return Color.lerp(
            bg,
            secondaryColor ?? const Color(0xFF141418),
            0.35,
          )!;
        }
        return lum < 0.4
            ? Color.lerp(bg, Colors.white, 0.055)!
            : Color.lerp(bg, Colors.black, 0.05)!;
      }
      return base.surface;
    }();

    final effectiveSurface = Color.alphaBlend(
      derivedSurface.withValues(alpha: cardOpacity.clamp(0.0, 1.0)),
      bg,
    );
    final refLum = cardOpacity >= 0.45
        ? effectiveSurface.computeLuminance()
        : bg.computeLuminance();
    final samePolarity =
        (bg.computeLuminance() < 0.42) ==
        (effectiveSurface.computeLuminance() < 0.42);
    final contrastSecondaryBg = samePolarity ? bg : effectiveSurface;

    final rawTextPrimary = cardTextColor ??
        (refLum > 0.42 ? const Color(0xFF1E1810) : const Color(0xFFEFE4CC));
    final textPrimary = _ensureReadableContrast(
      rawTextPrimary,
      effectiveSurface,
      contrastSecondaryBg,
      minRatio: 4.5,
    );
    final rawTextMuted = Color.lerp(textPrimary, effectiveSurface, 0.38)!;
    final textMuted = _ensureReadableContrast(
      rawTextMuted,
      effectiveSurface,
      contrastSecondaryBg,
      minRatio: 3.2,
    );
    final rawAccent = cardAccentColor ?? accentColor ?? base.accent;
    final accent = _ensureReadableContrast(
      rawAccent,
      effectiveSurface,
      contrastSecondaryBg,
      minRatio: 4.5,
    );
    final onAccent = accent.computeLuminance() > 0.45
        ? const Color(0xFF15120E)
        : const Color(0xFFFDF8EE);
    final borderBase =
        cardBorderColor ?? Color.lerp(derivedSurface, textPrimary, 0.16)!;
    final border = borderBase.withValues(alpha: cardBorderOpacity);
    final pillSurface = Color.lerp(
      derivedSurface,
      textPrimary,
      0.08,
    )!.withValues(alpha: cardOpacity.clamp(0.45, 0.96));

    return base.copyWith(
      background: bg,
      surface: derivedSurface,
      pillSurface: pillSurface,
      border: border,
      textPrimary: textPrimary,
      textMuted: textMuted,
      accent: accent,
      onAccent: onAccent,
    );
  }

  static double _contrastRatio(Color a, Color b) {
    final l1 = a.computeLuminance();
    final l2 = b.computeLuminance();
    return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
  }

  /// Guarantees legibility when an author selects same-polarity colors (e.g.
  /// pure black accent or text on an all-black void card).
  static Color _ensureReadableContrast(
    Color candidate,
    Color bgA,
    Color bgB, {
    required double minRatio,
  }) {
    bool passes(Color c) =>
        _contrastRatio(c, bgA) >= minRatio &&
        _contrastRatio(c, bgB) >= minRatio;

    if (passes(candidate)) return candidate;

    final avgLum = (bgA.computeLuminance() + bgB.computeLuminance()) * 0.5;
    final lighten = avgLum < 0.42;
    final anchor = lighten ? const Color(0xFFEFE4CC) : const Color(0xFF1E1810);
    final hsl = HSLColor.fromColor(candidate);

    if (hsl.saturation < 0.08) {
      for (var step = 2; step <= 10; step++) {
        final mixed = Color.lerp(candidate, anchor, step / 10.0)!;
        if (passes(mixed)) return mixed;
      }
      return anchor;
    }

    var best = candidate;
    for (var step = 1; step <= 14; step++) {
      final frac = step / 14.0;
      final nextL = lighten
          ? hsl.lightness + (0.86 - hsl.lightness) * frac
          : hsl.lightness * (1.0 - 0.85 * frac);
      final shifted = hsl.withLightness(nextL.clamp(0.06, 0.92)).toColor();
      best = shifted;
      if (passes(shifted)) return shifted;
    }
    return passes(best) ? best : anchor;
  }

  static Color? _parseHex(String? raw) =>
      raw == null ? null : CodexMarkup.tryParseColor(raw);

  static String? _cleanHex(String? raw) {
    final parsed = _parseHex(raw);
    return parsed == null ? null : CodexMarkup.formatColorHex(parsed);
  }

  static CodexBackdropStyle fromPreset(CodexBackdropPreset preset) =>
      switch (preset) {
        CodexBackdropPreset.defaultCodex => const CodexBackdropStyle(),
        CodexBackdropPreset.abyssalVoid => const CodexBackdropStyle(
          preset: CodexBackdropPreset.abyssalVoid,
          fillMode: CodexBackdropFillMode.radialAura,
          primaryColorHex: '#07050C',
          secondaryColorHex: '#170B26',
          accentColorHex: '#A679CF',
          cardSurfaceColorHex: '#0B0812',
          cardBorderColorHex: '#492E66',
          cardGlowColorHex: '#A679CF',
          cardAccentColorHex: '#C29BE8',
          vignetteIntensity: 0.55,
          mistIntensity: 0.65,
          effect: CodexBackdropEffect.voidRipples,
          effectSpeed: 0.9,
          effectDensity: 0.65,
          cardOpacity: 0.82,
        ),
        CodexBackdropPreset.crimsonCrypt => const CodexBackdropStyle(
          preset: CodexBackdropPreset.crimsonCrypt,
          fillMode: CodexBackdropFillMode.linearGradient,
          primaryColorHex: '#120608',
          secondaryColorHex: '#280B10',
          accentColorHex: '#D0604A',
          cardSurfaceColorHex: '#18090C',
          cardBorderColorHex: '#6B2622',
          cardGlowColorHex: '#D0604A',
          cardAccentColorHex: '#E07A64',
          gradientAngleDeg: 145,
          vignetteIntensity: 0.6,
          mistIntensity: 0.5,
          effect: CodexBackdropEffect.embers,
          effectSpeed: 1.0,
          effectDensity: 0.7,
          cardOpacity: 0.84,
        ),
        CodexBackdropPreset.gildedSanctuary => const CodexBackdropStyle(
          preset: CodexBackdropPreset.gildedSanctuary,
          fillMode: CodexBackdropFillMode.radialAura,
          primaryColorHex: '#141008',
          secondaryColorHex: '#2A200E',
          accentColorHex: '#D2A94C',
          cardSurfaceColorHex: '#1B150B',
          cardBorderColorHex: '#7A6027',
          cardGlowColorHex: '#D2A94C',
          cardAccentColorHex: '#E3BD66',
          vignetteIntensity: 0.4,
          mistIntensity: 0.55,
          effect: CodexBackdropEffect.dustMotes,
          effectSpeed: 0.85,
          effectDensity: 0.6,
          cardOpacity: 0.86,
        ),
        CodexBackdropPreset.verdantRuins => const CodexBackdropStyle(
          preset: CodexBackdropPreset.verdantRuins,
          fillMode: CodexBackdropFillMode.linearGradient,
          primaryColorHex: '#07120D',
          secondaryColorHex: '#12291E',
          accentColorHex: '#6FAE7A',
          cardSurfaceColorHex: '#0A1711',
          cardBorderColorHex: '#2F5940',
          cardGlowColorHex: '#6FAE7A',
          cardAccentColorHex: '#85C790',
          gradientAngleDeg: 160,
          vignetteIntensity: 0.48,
          mistIntensity: 0.58,
          effect: CodexBackdropEffect.auroraMist,
          effectSpeed: 0.9,
          effectDensity: 0.65,
          cardOpacity: 0.84,
        ),
        CodexBackdropPreset.astralObservatory => const CodexBackdropStyle(
          preset: CodexBackdropPreset.astralObservatory,
          fillMode: CodexBackdropFillMode.radialAura,
          primaryColorHex: '#060B18',
          secondaryColorHex: '#101F3E',
          accentColorHex: '#7FA3C7',
          cardSurfaceColorHex: '#091124',
          cardBorderColorHex: '#324F7A',
          cardGlowColorHex: '#5CC8D7',
          cardAccentColorHex: '#8CC4E8',
          vignetteIntensity: 0.5,
          mistIntensity: 0.45,
          effect: CodexBackdropEffect.starfield,
          effectSpeed: 0.95,
          effectDensity: 0.75,
          cardOpacity: 0.82,
        ),
        CodexBackdropPreset.stormTempest => const CodexBackdropStyle(
          preset: CodexBackdropPreset.stormTempest,
          fillMode: CodexBackdropFillMode.linearGradient,
          primaryColorHex: '#0B1016',
          secondaryColorHex: '#1A2633',
          accentColorHex: '#5CC8D7',
          cardSurfaceColorHex: '#0E161F',
          cardBorderColorHex: '#344B60',
          cardGlowColorHex: '#7FA3C7',
          cardAccentColorHex: '#7CD5E2',
          gradientAngleDeg: 115,
          vignetteIntensity: 0.55,
          mistIntensity: 0.4,
          effect: CodexBackdropEffect.rain,
          effectSpeed: 1.25,
          effectDensity: 0.75,
          cardOpacity: 0.84,
        ),
        CodexBackdropPreset.parchmentScriptorium => const CodexBackdropStyle(
          preset: CodexBackdropPreset.parchmentScriptorium,
          fillMode: CodexBackdropFillMode.vignette,
          primaryColorHex: '#231A0F',
          secondaryColorHex: '#3D2B16',
          accentColorHex: '#E0AE5B',
          cardSurfaceColorHex: '#2C2113',
          cardBorderColorHex: '#8A6414',
          cardGlowColorHex: '#D2A94C',
          cardAccentColorHex: '#E5BA6B',
          vignetteIntensity: 0.52,
          mistIntensity: 0.42,
          effect: CodexBackdropEffect.runicRings,
          effectSpeed: 0.7,
          effectDensity: 0.55,
          cardOpacity: 0.88,
        ),
        CodexBackdropPreset.custom => const CodexBackdropStyle(
          preset: CodexBackdropPreset.custom,
          primaryColorHex: '#08080A',
          secondaryColorHex: '#16161C',
          accentColorHex: '#C8CDD6',
          cardSurfaceColorHex: '#0D0D12',
        ),
      };

  CodexBackdropStyle copyWith({
    CodexBackdropPreset? preset,
    CodexBackdropFillMode? fillMode,
    String? primaryColorHex,
    bool clearPrimaryColor = false,
    String? secondaryColorHex,
    bool clearSecondaryColor = false,
    String? accentColorHex,
    bool clearAccentColor = false,
    String? cardSurfaceColorHex,
    bool clearCardSurfaceColor = false,
    String? cardBorderColorHex,
    bool clearCardBorderColor = false,
    String? cardGlowColorHex,
    bool clearCardGlowColor = false,
    String? cardAccentColorHex,
    bool clearCardAccentColor = false,
    String? cardTextColorHex,
    bool clearCardTextColor = false,
    double? gradientAngleDeg,
    double? vignetteIntensity,
    double? mistIntensity,
    CodexBackdropEffect? effect,
    double? effectSpeed,
    double? effectDensity,
    double? cardOpacity,
    double? cardBorderOpacity,
  }) => CodexBackdropStyle(
    preset: preset ?? this.preset,
    fillMode: fillMode ?? this.fillMode,
    primaryColorHex: clearPrimaryColor
        ? null
        : (primaryColorHex ?? this.primaryColorHex),
    secondaryColorHex: clearSecondaryColor
        ? null
        : (secondaryColorHex ?? this.secondaryColorHex),
    accentColorHex: clearAccentColor
        ? null
        : (accentColorHex ?? this.accentColorHex),
    cardSurfaceColorHex: clearCardSurfaceColor
        ? null
        : (cardSurfaceColorHex ?? this.cardSurfaceColorHex),
    cardBorderColorHex: clearCardBorderColor
        ? null
        : (cardBorderColorHex ?? this.cardBorderColorHex),
    cardGlowColorHex: clearCardGlowColor
        ? null
        : (cardGlowColorHex ?? this.cardGlowColorHex),
    cardAccentColorHex: clearCardAccentColor
        ? null
        : (cardAccentColorHex ?? this.cardAccentColorHex),
    cardTextColorHex: clearCardTextColor
        ? null
        : (cardTextColorHex ?? this.cardTextColorHex),
    gradientAngleDeg: (gradientAngleDeg ?? this.gradientAngleDeg).clamp(
      0.0,
      360.0,
    ),
    vignetteIntensity: (vignetteIntensity ?? this.vignetteIntensity).clamp(
      0.0,
      1.0,
    ),
    mistIntensity: (mistIntensity ?? this.mistIntensity).clamp(0.0, 1.0),
    effect: effect ?? this.effect,
    effectSpeed: (effectSpeed ?? this.effectSpeed).clamp(0.25, 2.0),
    effectDensity: (effectDensity ?? this.effectDensity).clamp(0.1, 1.0),
    cardOpacity: (cardOpacity ?? this.cardOpacity).clamp(0.0, 1.0),
    cardBorderOpacity: (cardBorderOpacity ?? this.cardBorderOpacity).clamp(
      0.0,
      1.0,
    ),
  );

  Map<String, dynamic> toMap() => {
    'preset': preset.key,
    'fillMode': fillMode.key,
    if (primaryColorHex != null) 'primaryColorHex': primaryColorHex,
    if (secondaryColorHex != null) 'secondaryColorHex': secondaryColorHex,
    if (accentColorHex != null) 'accentColorHex': accentColorHex,
    if (cardSurfaceColorHex != null) 'cardSurfaceColorHex': cardSurfaceColorHex,
    if (cardBorderColorHex != null) 'cardBorderColorHex': cardBorderColorHex,
    if (cardGlowColorHex != null) 'cardGlowColorHex': cardGlowColorHex,
    if (cardAccentColorHex != null) 'cardAccentColorHex': cardAccentColorHex,
    if (cardTextColorHex != null) 'cardTextColorHex': cardTextColorHex,
    'gradientAngleDeg': gradientAngleDeg,
    'vignetteIntensity': vignetteIntensity,
    'mistIntensity': mistIntensity,
    'effect': effect.key,
    'effectSpeed': effectSpeed,
    'effectDensity': effectDensity,
    'cardOpacity': cardOpacity,
    'cardBorderOpacity': cardBorderOpacity,
  };

  Map<String, dynamic> toJson() => toMap();

  static CodexBackdropStyle? tryFromMap(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.map((k, v) => MapEntry(k.toString(), v));
    return CodexBackdropStyle(
      preset: CodexBackdropPreset.fromKey(map['preset'] as String?),
      fillMode: CodexBackdropFillMode.fromKey(map['fillMode'] as String?),
      primaryColorHex: _cleanHex(map['primaryColorHex'] as String?),
      secondaryColorHex: _cleanHex(map['secondaryColorHex'] as String?),
      accentColorHex: _cleanHex(map['accentColorHex'] as String?),
      cardSurfaceColorHex: _cleanHex(map['cardSurfaceColorHex'] as String?),
      cardBorderColorHex: _cleanHex(map['cardBorderColorHex'] as String?),
      cardGlowColorHex: _cleanHex(map['cardGlowColorHex'] as String?),
      cardAccentColorHex: _cleanHex(map['cardAccentColorHex'] as String?),
      cardTextColorHex: _cleanHex(map['cardTextColorHex'] as String?),
      gradientAngleDeg:
          ((map['gradientAngleDeg'] as num?)?.toDouble() ?? 135.0).clamp(
            0.0,
            360.0,
          ),
      vignetteIntensity:
          ((map['vignetteIntensity'] as num?)?.toDouble() ?? 0.35).clamp(
            0.0,
            1.0,
          ),
      mistIntensity:
          ((map['mistIntensity'] as num?)?.toDouble() ?? 0.45).clamp(0.0, 1.0),
      effect: CodexBackdropEffect.fromKey(map['effect'] as String?),
      effectSpeed: ((map['effectSpeed'] as num?)?.toDouble() ?? 1.0).clamp(
        0.25,
        2.0,
      ),
      effectDensity: ((map['effectDensity'] as num?)?.toDouble() ?? 0.6).clamp(
        0.1,
        1.0,
      ),
      cardOpacity: ((map['cardOpacity'] as num?)?.toDouble() ?? 0.86).clamp(
        0.0,
        1.0,
      ),
      cardBorderOpacity:
          ((map['cardBorderOpacity'] as num?)?.toDouble() ?? 1.0).clamp(
            0.0,
            1.0,
          ),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CodexBackdropStyle &&
          preset == other.preset &&
          fillMode == other.fillMode &&
          primaryColorHex == other.primaryColorHex &&
          secondaryColorHex == other.secondaryColorHex &&
          accentColorHex == other.accentColorHex &&
          cardSurfaceColorHex == other.cardSurfaceColorHex &&
          cardBorderColorHex == other.cardBorderColorHex &&
          cardGlowColorHex == other.cardGlowColorHex &&
          cardAccentColorHex == other.cardAccentColorHex &&
          cardTextColorHex == other.cardTextColorHex &&
          gradientAngleDeg == other.gradientAngleDeg &&
          vignetteIntensity == other.vignetteIntensity &&
          mistIntensity == other.mistIntensity &&
          effect == other.effect &&
          effectSpeed == other.effectSpeed &&
          effectDensity == other.effectDensity &&
          cardOpacity == other.cardOpacity &&
          cardBorderOpacity == other.cardBorderOpacity;

  @override
  int get hashCode => Object.hash(
    preset,
    fillMode,
    primaryColorHex,
    secondaryColorHex,
    accentColorHex,
    cardSurfaceColorHex,
    cardBorderColorHex,
    cardGlowColorHex,
    cardAccentColorHex,
    cardTextColorHex,
    gradientAngleDeg,
    vignetteIntensity,
    mistIntensity,
    effect,
    effectSpeed,
    effectDensity,
    cardOpacity,
    cardBorderOpacity,
  );
}
