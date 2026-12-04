import 'package:material_ui/material_ui.dart';
import '../core/markup/codex_markup.dart';
import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';
import 'codex_ambient_shell.dart';
import 'codex_components.dart';

Future<({Color? color})?> showCodexColorPickerDialog(
  BuildContext context, {
  required Color initialColor,
  String title = 'CHOOSE COLOR',
  String subtitle = 'Pick a Codex swatch or tune custom RGB / Hex.',
  List<({String name, Color color})> swatches = CodexMarkup.namedColors,
  Widget Function(Color color)? previewBuilder,
}) => showDialog<({Color? color})>(
  context: context,
  builder: (_) => _CodexColorPickerDialog(
    initialColor: initialColor,
    title: title,
    subtitle: subtitle,
    swatches: swatches,
    previewBuilder: previewBuilder,
  ),
);

class _CodexColorPickerDialog extends StatefulWidget {
  const _CodexColorPickerDialog({
    required this.initialColor,
    required this.title,
    required this.subtitle,
    required this.swatches,
    this.previewBuilder,
  });

  final Color initialColor;
  final String title;
  final String subtitle;
  final List<({String name, Color color})> swatches;
  final Widget Function(Color color)? previewBuilder;

  @override
  State<_CodexColorPickerDialog> createState() =>
      _CodexColorPickerDialogState();
}

class _CodexColorPickerDialogState extends State<_CodexColorPickerDialog> {
  late Color _color = widget.initialColor;
  late final TextEditingController _hexCtrl = TextEditingController(
    text: CodexMarkup.formatColorHex(widget.initialColor),
  );

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  void _setColor(Color next, {bool updateHex = true}) {
    setState(() {
      _color = next;
      if (updateHex) _hexCtrl.text = CodexMarkup.formatColorHex(next);
    });
  }

  int _chan(double unit) => (unit * 255).round().clamp(0, 255);

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final r = _chan(_color.r);
    final g = _chan(_color.g);
    final b = _chan(_color.b);
    final activeHex = CodexMarkup.formatColorHex(_color);

    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 560),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: CodexTypography.dossierTitle(p.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                widget.subtitle,
                style: CodexTypography.metadata(p.textMuted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in widget.swatches)
                    CodexChip(
                      label: entry.name,
                      selected:
                          CodexMarkup.formatColorHex(entry.color) == activeHex,
                      dotColor: entry.color,
                      onTap: () => _setColor(entry.color),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              _RgbSliderRow(
                label: 'R',
                value: r,
                activeColor: const Color(0xFFD0604A),
                onChanged: (v) => _setColor(Color.fromARGB(255, v, g, b)),
              ),
              _RgbSliderRow(
                label: 'G',
                value: g,
                activeColor: const Color(0xFF6FAE7A),
                onChanged: (v) => _setColor(Color.fromARGB(255, r, v, b)),
              ),
              _RgbSliderRow(
                label: 'B',
                value: b,
                activeColor: const Color(0xFF7FA3C7),
                onChanged: (v) => _setColor(Color.fromARGB(255, r, g, v)),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _color,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: p.border),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _hexCtrl,
                      style: CodexTypography.body(p.textPrimary),
                      decoration: const InputDecoration(hintText: '#RRGGBB'),
                      onChanged: (raw) {
                        final parsed = CodexMarkup.tryParseColor(raw);
                        if (parsed != null) _setColor(parsed, updateHex: false);
                      },
                    ),
                  ),
                ],
              ),
              if (widget.previewBuilder != null) ...[
                const SizedBox(height: 12),
                CodexSectionCard(
                  padding: const EdgeInsets.all(12),
                  child: widget.previewBuilder!(_color),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: CodexButton(
                      label: 'Reset',
                      filled: false,
                      mutedOutline: true,
                      onTap: () => Navigator.of(context).pop((color: null)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CodexButton(
                      label: 'Apply Color',
                      onTap: () => Navigator.of(context).pop((color: _color)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RgbSliderRow extends StatelessWidget {
  const _RgbSliderRow({
    required this.label,
    required this.value,
    required this.activeColor,
    required this.onChanged,
  });

  final String label;
  final int value;
  final Color activeColor;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Row(
      children: [
        SizedBox(
          width: 18,
          child: Text(label, style: CodexTypography.chip(p.textMuted)),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 255,
            activeColor: activeColor,
            onChanged: (d) => onChanged(d.round()),
          ),
        ),
        SizedBox(
          width: 30,
          child: Text(
            '$value',
            textAlign: TextAlign.right,
            style: CodexTypography.metadata(p.textMuted),
          ),
        ),
      ],
    );
  }
}
