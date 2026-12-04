import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

enum CodexThemeMode { dark, light, papyrus }

enum AnomalyClass {
  beneficial('Beneficial', Color(0xFF6FAE7A)),
  harmless('Harmless', Color(0xFF7FA3C7)),
  cursed('Cursed', Color(0xFFA679CF)),
  dangerous('Dangerous', Color(0xFFD0604A));

  const AnomalyClass(this.label, this.color);
  final String label;
  final Color color;

  /// Neutral gilded accent for anomalies that belong to none of the 4 preset
  /// tiers (e.g. `???`, `Unclassified`, `Esoteric`).
  static const Color unclassifiedColor = Color(0xFFC8A96E);

  /// Resolves the matching base tier from either an exact tier name
  /// (`Beneficial`) or a qualified class label (`Beneficial/Limited`), returning
  /// `null` when [value] does not belong to any preset category (e.g. `???`).
  static AnomalyClass? tryFromString(String? value) {
    final norm = value?.trim().toLowerCase() ?? '';
    if (norm.isEmpty) return null;

    for (final c in AnomalyClass.values) {
      if (c.label.toLowerCase() == norm) return c;
    }

    final head = norm.split('/').first.trim();
    for (final c in AnomalyClass.values) {
      if (c.label.toLowerCase() == head) return c;
    }

    for (final c in AnomalyClass.values) {
      if (norm.contains(c.label.toLowerCase())) return c;
    }
    return null;
  }

  /// Resolves a base tier for enum storage compatibility, falling back to
  /// [AnomalyClass.cursed] for legacy callers when a label is unclassified.
  static AnomalyClass fromString(String? value) =>
      tryFromString(value) ?? AnomalyClass.cursed;

  /// Returns the tier badge color for [label], or [unclassifiedColor] when
  /// [label] does not belong to any preset tier.
  static Color colorForLabel(String? label) =>
      tryFromString(label)?.color ?? unclassifiedColor;

  /// Applies [nextBase] to [currentText], preserving any `/qualifier` suffix
  /// when the current text already starts with a known base class.
  static String applyBaseSelection(String currentText, AnomalyClass nextBase) {
    final trimmed = currentText.trim();
    if (trimmed.isEmpty) return nextBase.label;

    final slashIndex = trimmed.indexOf('/');
    if (slashIndex == -1) {
      return nextBase.label;
    }

    final head = trimmed.substring(0, slashIndex).trim().toLowerCase();
    final matchesBase = AnomalyClass.values.any(
      (c) => c.label.toLowerCase() == head,
    );
    if (!matchesBase) return nextBase.label;

    final rawHead = trimmed.substring(0, slashIndex);
    final trailingSpace = rawHead.endsWith(' ') ? ' ' : '';
    final rest = trimmed.substring(slashIndex);
    return '${nextBase.label}$trailingSpace$rest';
  }
}

@immutable
class CodexPalette extends ThemeExtension<CodexPalette> {
  const CodexPalette({
    required this.mode,
    required this.background,
    required this.surface,
    required this.pillSurface,
    required this.border,
    required this.textPrimary,
    required this.textMuted,
    required this.accent,
    required this.onAccent,
    required this.danger,
  });

  final CodexThemeMode mode;
  final Color background;
  final Color surface;
  final Color pillSurface;
  final Color border;
  final Color textPrimary;
  final Color textMuted;
  final Color accent;
  final Color onAccent;
  final Color danger;

  static const dark = CodexPalette(
    mode: CodexThemeMode.dark,
    background: Color(0xFF120F0B),
    surface: Color(0xFF1D1812),
    pillSurface: Color(0xFF2A2319),
    border: Color(0xFF3B3224),
    textPrimary: Color(0xFFEFE4CC),
    textMuted: Color(0xFFA39676),
    accent: Color(0xFFD2A94C),
    onAccent: Color(0xFF1A1408),
    danger: Color(0xFFD0604A),
  );

  static const light = CodexPalette(
    mode: CodexThemeMode.light,
    background: Color(0xFFF6F1E3),
    surface: Color(0xFFEBE3CD),
    pillSurface: Color(0xFFDDD2B4),
    border: Color(0xFFC9BC97),
    textPrimary: Color(0xFF2B2114),
    textMuted: Color(0xFF6F5F3D),
    accent: Color(0xFF8A6414),
    onAccent: Color(0xFFFFF6DC),
    danger: Color(0xFFD0604A),
  );

  static const papyrus = CodexPalette(
    mode: CodexThemeMode.papyrus,
    background: Color(0xFFE6D3A0),
    surface: Color(0xFFDCC78C),
    pillSurface: Color(0xFFCDB677),
    border: Color(0xFFB59D5C),
    textPrimary: Color(0xFF3A2A10),
    textMuted: Color(0xFF6B5527),
    accent: Color(0xFF7A4F0C),
    onAccent: Color(0xFFFFF2D0),
    danger: Color(0xFFD0604A),
  );

  static CodexPalette forMode(CodexThemeMode mode) => switch (mode) {
    CodexThemeMode.dark => dark,
    CodexThemeMode.light => light,
    CodexThemeMode.papyrus => papyrus,
  };

  @override
  CodexPalette copyWith({
    CodexThemeMode? mode,
    Color? background,
    Color? surface,
    Color? pillSurface,
    Color? border,
    Color? textPrimary,
    Color? textMuted,
    Color? accent,
    Color? onAccent,
    Color? danger,
  }) => CodexPalette(
    mode: mode ?? this.mode,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    pillSurface: pillSurface ?? this.pillSurface,
    border: border ?? this.border,
    textPrimary: textPrimary ?? this.textPrimary,
    textMuted: textMuted ?? this.textMuted,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    danger: danger ?? this.danger,
  );

  @override
  CodexPalette lerp(ThemeExtension<CodexPalette>? other, double t) {
    if (other is! CodexPalette) return this;
    return CodexPalette(
      mode: t < 0.5 ? mode : other.mode,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      pillSurface: Color.lerp(pillSurface, other.pillSurface, t)!,
      border: Color.lerp(border, other.border, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

abstract final class CodexTypography {
  static final TextStyle _cinzelBase = GoogleFonts.cinzel();
  static final TextStyle _garamondBase = GoogleFonts.cormorantGaramond();
  static final TextStyle _figtreeBase = GoogleFonts.figtree();

  static void warmUp() {
    _cinzelBase;
    _garamondBase;
    _figtreeBase;
  }

  static TextStyle screenTitle(Color color) => _cinzelBase.copyWith(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 1.2,
    letterSpacing: 0.85,
    color: color,
  );

  static TextStyle dossierTitle(Color color) => _cinzelBase.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: color,
  );

  static TextStyle warningHeading(Color color) => _cinzelBase.copyWith(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    height: 1.2,
    color: color,
  );

  static TextStyle cardTitle(Color color) => _garamondBase.copyWith(
    fontSize: 19,
    fontWeight: FontWeight.w600,
    height: 1.15,
    color: color,
  );

  static TextStyle transcript(Color color, {double fontSize = 17}) =>
      _garamondBase.copyWith(
        fontSize: fontSize,
        fontWeight: FontWeight.w400,
        height: 1.55,
        color: color,
      );

  static TextStyle textArea(Color color) => _garamondBase.copyWith(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: color,
  );

  static TextStyle body(Color color) => _figtreeBase.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.45,
    color: color,
  );

  static TextStyle button(Color color) => _figtreeBase.copyWith(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.45,
    color: color,
  );

  static TextStyle dossierLabel(Color color, {bool active = false}) =>
      _figtreeBase.copyWith(
        fontSize: 12,
        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
        height: 1.45,
        color: color,
      );

  static TextStyle chip(Color color) => _figtreeBase.copyWith(
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    height: 1.45,
    color: color,
  );

  static TextStyle metadata(Color color) => _figtreeBase.copyWith(
    fontSize: 11.5,
    fontWeight: FontWeight.w400,
    height: 1.45,
    color: color,
  );

  static TextStyle artifactId(Color color) => _figtreeBase.copyWith(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.45,
    color: color,
  );

  static TextStyle fallbackCaption(Color color) => _figtreeBase.copyWith(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.45,
    letterSpacing: 0.66,
    color: color,
  );

  static TextStyle badge(Color color) => _figtreeBase.copyWith(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    height: 1.45,
    color: color,
  );

  static TextStyle navLabel(Color color, {bool active = false}) =>
      _figtreeBase.copyWith(
        fontSize: 10.5,
        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
        height: 1.45,
        color: color,
      );
}
