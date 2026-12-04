import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/markup/codex_markup.dart';
import '../../../core/theme/codex_theme.dart';
import '../../../core/theme/codex_tokens.dart';
import '../../../models/codex_backdrop_style.dart';
import '../../../widgets/codex_ambient_shell.dart';
import '../../../widgets/codex_color_picker_dialog.dart';
import '../../../widgets/codex_components.dart';

class BackdropCustomizerSection extends StatefulWidget {
  const BackdropCustomizerSection({
    super.key,
    this.headerKey,
    required this.style,
    required this.titleListenable,
    required this.onChanged,
  });

  final GlobalKey? headerKey;

  final CodexBackdropStyle style;
  final ValueListenable<TextEditingValue> titleListenable;
  final ValueChanged<CodexBackdropStyle> onChanged;

  @override
  State<BackdropCustomizerSection> createState() =>
      _BackdropCustomizerSectionState();
}

class _BackdropCustomizerSectionState extends State<BackdropCustomizerSection> {
  static const _backdropSwatches = <({String name, Color color})>[
    (name: 'Pure Black', color: Color(0xFF000000)),
    (name: 'Void', color: Color(0xFF0A0A0D)),
    (name: 'Abyss Violet', color: Color(0xFF1C0E2E)),
    (name: 'Blood Noir', color: Color(0xFF2B0D12)),
    (name: 'Forest Moss', color: Color(0xFF12291E)),
    (name: 'Midnight', color: Color(0xFF101F3E)),
    (name: 'Bronze Umber', color: Color(0xFF2A200E)),
    (name: 'Storm Slate', color: Color(0xFF1A2633)),
    (name: 'Silver', color: Color(0xFFC8CDD6)),
    (name: 'Pure White', color: Color(0xFFF4F4F6)),
    (name: 'Gold', color: Color(0xFFD2A94C)),
    (name: 'Crimson', color: Color(0xFFD0604A)),
    (name: 'Violet', color: Color(0xFFA679CF)),
    (name: 'Emerald', color: Color(0xFF6FAE7A)),
    (name: 'Cyan', color: Color(0xFF5CC8D7)),
  ];

  late CodexBackdropStyle _style = widget.style;
  bool _expanded = false;

  @override
  void didUpdateWidget(covariant BackdropCustomizerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.style != oldWidget.style && widget.style != _style) {
      _style = widget.style;
    }
  }

  void _emit(CodexBackdropStyle next) {
    setState(() => _style = next);
    widget.onChanged(next);
  }

  void _updateCustom(CodexBackdropStyle next) {
    _emit(next.copyWith(preset: CodexBackdropPreset.custom));
  }

  Future<void> _pickColor({
    required String title,
    required Color fallback,
    required Color? current,
    required ValueChanged<String?> onPicked,
  }) async {
    final result = await showCodexColorPickerDialog(
      context,
      initialColor: current ?? fallback,
      title: title,
      subtitle: 'Choose a palette swatch or dial custom RGB / Hex.',
      swatches: _backdropSwatches,
    );
    if (result == null || !mounted) return;
    onPicked(
      result.color == null ? null : CodexMarkup.formatColorHex(result.color!),
    );
  }

  void _openFullPreview() {
    final title = widget.titleListenable.value.text.trim();
    Navigator.of(context, rootNavigator: true).push(
      buildCodexSlideRoute(
        _BackdropFullPreviewScreen(
          style: _style,
          title: title.isEmpty ? 'Untitled Dossier' : title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final style = _style;
    final resolved = style.isCustomized ? style.resolvePalette(p) : p;
    final primary = style.primaryColor ?? p.background;
    final secondary =
        style.secondaryColor ?? Color.lerp(primary, p.accent, 0.16)!;
    final accent = style.accentColor ?? AnomalyClass.cursed.color;

    return RepaintBoundary(
      child: CodexSectionCard(
        padding: const EdgeInsets.all(15),
        showGlow: false,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            key: widget.headerKey,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PAGE SURROUNDING & ATMOSPHERE',
                      style: CodexTypography.artifactId(p.accent),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      style.isCustomized
                          ? '${style.preset.label} · ${style.effect.label}'
                          : 'Default Codex ambient backdrop',
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ],
                ),
              ),
              CodexIconPillButton(
                label: 'Scene Preview',
                onTap: _openFullPreview,
              ),
              const SizedBox(width: 6),
              CodexIconPillButton(
                label: _expanded ? 'Hide Studio' : 'Customize',
                active: _expanded,
                onTap: () => setState(() => _expanded = !_expanded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 136,
              decoration: BoxDecoration(
                border: Border.all(color: p.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: CodexAmbientBackground(
                style: style,
                child: Builder(
                  builder: (innerCtx) {
                    final ip = innerCtx.codex;
                    return Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 290),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ip.pillSurface,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: ip.border),
                                  ),
                                  child: Text(
                                    '‹ Archive',
                                    style: CodexTypography.metadata(
                                      ip.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              CodexSectionCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ValueListenableBuilder<TextEditingValue>(
                                      valueListenable: widget.titleListenable,
                                      builder: (_, val, _) {
                                        final t = val.text.trim();
                                        return Text(
                                          t.isEmpty ? 'DOSSIER BOX PREVIEW' : t,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: CodexTypography.dossierLabel(
                                            ip.accent,
                                            active: true,
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Outer margins, box fill, borders & animations adapt together.',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: CodexTypography.metadata(
                                        ip.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final preset in CodexBackdropPreset.values.where(
                  (e) => e != CodexBackdropPreset.custom,
                )) ...[
                  CodexChip(
                    label: preset.label,
                    selected: style.preset == preset,
                    dotColor:
                        CodexBackdropStyle.fromPreset(preset).accentColor ??
                        p.accent,
                    onTap: () => _emit(CodexBackdropStyle.fromPreset(preset)),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 14),
            Divider(color: p.border, height: 1),
            const SizedBox(height: 12),
            Text('Fill Mode', style: CodexTypography.chip(p.textMuted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final mode in CodexBackdropFillMode.values)
                  CodexChip(
                    label: mode.label,
                    selected: style.fillMode == mode,
                    onTap: () => _updateCustom(style.copyWith(fillMode: mode)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Surrounding Colors', style: CodexTypography.chip(p.textMuted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ColorSlotChip(
                  label: 'Primary',
                  color: primary,
                  hasCustom: style.primaryColorHex != null,
                  onTap: () => _pickColor(
                    title: 'PRIMARY BACKDROP COLOR',
                    fallback: primary,
                    current: style.primaryColor,
                    onPicked: (hex) => _updateCustom(
                      hex == null
                          ? style.copyWith(clearPrimaryColor: true)
                          : style.copyWith(primaryColorHex: hex),
                    ),
                  ),
                ),
                if (style.fillMode != CodexBackdropFillMode.solid)
                  _ColorSlotChip(
                    label: 'Secondary',
                    color: secondary,
                    hasCustom: style.secondaryColorHex != null,
                    onTap: () => _pickColor(
                      title: 'SECONDARY GRADIENT COLOR',
                      fallback: secondary,
                      current: style.secondaryColor,
                      onPicked: (hex) => _updateCustom(
                        hex == null
                            ? style.copyWith(clearSecondaryColor: true)
                            : style.copyWith(secondaryColorHex: hex),
                      ),
                    ),
                  ),
                _ColorSlotChip(
                  label: 'Mist / Particles',
                  color: accent,
                  hasCustom: style.accentColorHex != null,
                  onTap: () => _pickColor(
                    title: 'MIST & PARTICLE COLOR',
                    fallback: accent,
                    current: style.accentColor,
                    onPicked: (hex) => _updateCustom(
                      hex == null
                          ? style.copyWith(clearAccentColor: true)
                          : style.copyWith(accentColorHex: hex),
                    ),
                  ),
                ),
              ],
            ),
            if (style.fillMode == CodexBackdropFillMode.linearGradient) ...[
              const SizedBox(height: 10),
              _TuningSlider(
                label: 'Gradient Angle',
                valueLabel: '${style.gradientAngleDeg.round()}°',
                value: style.gradientAngleDeg,
                min: 0,
                max: 360,
                onChanged: (v) =>
                    _updateCustom(style.copyWith(gradientAngleDeg: v)),
              ),
            ],
            const SizedBox(height: 10),
            Text('Animated Atmosphere', style: CodexTypography.chip(p.textMuted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final fx in CodexBackdropEffect.values)
                  CodexChip(
                    label: fx.label,
                    selected: style.effect == fx,
                    dotColor: fx == CodexBackdropEffect.none ? null : accent,
                    onTap: () => _updateCustom(style.copyWith(effect: fx)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _TuningSlider(
              label: 'Mist Glow',
              valueLabel: '${(style.mistIntensity * 100).round()}%',
              value: style.mistIntensity,
              min: 0,
              max: 1,
              onChanged: (v) => _updateCustom(style.copyWith(mistIntensity: v)),
            ),
            _TuningSlider(
              label: 'Edge Vignette',
              valueLabel: '${(style.vignetteIntensity * 100).round()}%',
              value: style.vignetteIntensity,
              min: 0,
              max: 1,
              onChanged: (v) =>
                  _updateCustom(style.copyWith(vignetteIntensity: v)),
            ),
            if (style.effect != CodexBackdropEffect.none) ...[
              _TuningSlider(
                label: 'Anim Speed',
                valueLabel: '${style.effectSpeed.toStringAsFixed(2)}x',
                value: style.effectSpeed,
                min: 0.25,
                max: 2.0,
                onChanged: (v) => _updateCustom(style.copyWith(effectSpeed: v)),
              ),
              _TuningSlider(
                label: 'Effect Density',
                valueLabel: '${(style.effectDensity * 100).round()}%',
                value: style.effectDensity,
                min: 0.1,
                max: 1.0,
                onChanged: (v) =>
                    _updateCustom(style.copyWith(effectDensity: v)),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Dossier Box & Card Styling',
              style: CodexTypography.chip(p.textMuted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ColorSlotChip(
                  label: 'Box Fill',
                  color: style.cardSurfaceColor ?? resolved.surface,
                  hasCustom: style.cardSurfaceColorHex != null,
                  onTap: () => _pickColor(
                    title: 'BOX FILL COLOR',
                    fallback: style.cardSurfaceColor ?? resolved.surface,
                    current: style.cardSurfaceColor,
                    onPicked: (hex) => _updateCustom(
                      hex == null
                          ? style.copyWith(clearCardSurfaceColor: true)
                          : style.copyWith(cardSurfaceColorHex: hex),
                    ),
                  ),
                ),
                _ColorSlotChip(
                  label: 'Box Border',
                  color: style.cardBorderColor ?? resolved.border,
                  hasCustom: style.cardBorderColorHex != null,
                  onTap: () => _pickColor(
                    title: 'BOX BORDER COLOR',
                    fallback: style.cardBorderColor ?? accent,
                    current: style.cardBorderColor,
                    onPicked: (hex) => _updateCustom(
                      hex == null
                          ? style.copyWith(clearCardBorderColor: true)
                          : style.copyWith(cardBorderColorHex: hex),
                    ),
                  ),
                ),
                _ColorSlotChip(
                  label: 'Box Glow',
                  color: style.cardGlowColor ?? accent,
                  hasCustom: style.cardGlowColorHex != null,
                  onTap: () => _pickColor(
                    title: 'BOX EDGE GLOW COLOR',
                    fallback: style.cardGlowColor ?? accent,
                    current: style.cardGlowColor,
                    onPicked: (hex) => _updateCustom(
                      hex == null
                          ? style.copyWith(clearCardGlowColor: true)
                          : style.copyWith(cardGlowColorHex: hex),
                    ),
                  ),
                ),
                _ColorSlotChip(
                  label: 'Box Accent',
                  color: style.cardAccentColor ?? resolved.accent,
                  hasCustom: style.cardAccentColorHex != null,
                  onTap: () => _pickColor(
                    title: 'BOX HEADING & ACCENT COLOR',
                    fallback: style.cardAccentColor ?? resolved.accent,
                    current: style.cardAccentColor,
                    onPicked: (hex) => _updateCustom(
                      hex == null
                          ? style.copyWith(clearCardAccentColor: true)
                          : style.copyWith(cardAccentColorHex: hex),
                    ),
                  ),
                ),
                _ColorSlotChip(
                  label: 'Box Text',
                  color: style.cardTextColor ?? resolved.textPrimary,
                  hasCustom: style.cardTextColorHex != null,
                  onTap: () => _pickColor(
                    title: 'BOX & PROSE TEXT COLOR',
                    fallback: style.cardTextColor ?? resolved.textPrimary,
                    current: style.cardTextColor,
                    onPicked: (hex) => _updateCustom(
                      hex == null
                          ? style.copyWith(clearCardTextColor: true)
                          : style.copyWith(cardTextColorHex: hex),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _TuningSlider(
              label: 'Box Opacity',
              valueLabel: '${(style.cardOpacity * 100).round()}%',
              value: style.cardOpacity,
              min: 0.0,
              max: 1.0,
              onChanged: (v) => _updateCustom(style.copyWith(cardOpacity: v)),
            ),
            _TuningSlider(
              label: 'Border Opacity',
              valueLabel: '${(style.cardBorderOpacity * 100).round()}%',
              value: style.cardBorderOpacity,
              min: 0.0,
              max: 1.0,
              onChanged: (v) =>
                  _updateCustom(style.copyWith(cardBorderOpacity: v)),
            ),
            if (style.isCustomized) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: CodexIconPillButton(
                  label: 'Reset to Default',
                  onTap: () => _emit(const CodexBackdropStyle()),
                ),
              ),
            ],
          ],
        ],
      ),
    ),
    );
  }
}

class _ColorSlotChip extends StatelessWidget {
  const _ColorSlotChip({
    required this.label,
    required this.color,
    required this.hasCustom,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool hasCustom;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: hasCustom ? p.accent.withValues(alpha: 0.14) : p.pillSurface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: hasCustom ? p.accent : p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: p.border),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: CodexTypography.chip(
                hasCustom ? p.accent : p.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TuningSlider extends StatelessWidget {
  const _TuningSlider({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Row(
      children: [
        SizedBox(
          width: 102,
          child: Text(label, style: CodexTypography.metadata(p.textMuted)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            activeColor: p.accent,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 48,
          child: Text(
            valueLabel,
            textAlign: TextAlign.right,
            style: CodexTypography.metadata(p.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _BackdropFullPreviewScreen extends StatelessWidget {
  const _BackdropFullPreviewScreen({
    required this.style,
    required this.title,
  });

  final CodexBackdropStyle style;
  final String title;

  @override
  Widget build(BuildContext context) {
    final basePalette = context.codex;
    return Scaffold(
      backgroundColor: style.primaryColor ?? basePalette.background,
      body: CodexAmbientBackground(
        style: style,
        child: Builder(
          builder: (innerCtx) {
            final p = innerCtx.codex;
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 740),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: CodexIconPillButton(
                            label: '‹ Back to Studio',
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        CodexSectionCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: CodexTypography.screenTitle(
                                  p.textPrimary,
                                ).copyWith(fontSize: 21),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Preset: ${style.preset.label} · Effect: ${style.effect.label}',
                                style: CodexTypography.metadata(p.textMuted),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        CodexSectionCard(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'LOG DESCRIPTION',
                                style: CodexTypography.artifactId(p.accent),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'This full-screen preview shows how your custom surrounding, box fill, borders, headings, ambient animation, and vignette blend together while reading.',
                                style: CodexTypography.transcript(
                                  p.textPrimary,
                                  fontSize: 17,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
