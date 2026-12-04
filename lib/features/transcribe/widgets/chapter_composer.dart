import 'package:material_ui/material_ui.dart';
import '../../../core/markup/codex_markup.dart';
import '../../../core/markup/codex_markup_controller.dart';
import '../../../core/theme/codex_theme.dart';
import '../../../core/theme/codex_tokens.dart';
import '../../../widgets/codex_ambient_shell.dart';
import '../../../widgets/codex_color_picker_dialog.dart';
import '../../../widgets/codex_components.dart';
import '../../../widgets/codex_rich_text.dart';
import 'codex_log_picker_sheet.dart';

/// Opens the all-in-one formatting studio dialog (`Font`, `Size`, `Color`,
/// `Effects`, `Data Expunged/Corrupted`, and `Link Log`) for any
/// [CodexMarkupEditingController], returning the updated [TextEditingValue]
/// if applied.
Future<TextEditingValue?> showCodexFormatDialog(
  BuildContext context, {
  required TextEditingValue snapshot,
  double baseFontSize = 17.0,
}) async {
  final styles = CodexMarkup.inspectSelectionStyles(snapshot);
  final result = await showDialog<_CompositeFormatResult>(
    context: context,
    builder: (_) => _FormatSelectionDialog(
      initialText: styles.selectedPlainText,
      initialFont: styles.font,
      initialSize: styles.size,
      initialColor: styles.color,
      initialEffects: styles.effects,
      initialLink: styles.link,
      baseFontSize: baseFontSize,
    ),
  );
  if (result == null) return null;
  return CodexMarkup.applyCompositeFormatting(
    snapshot,
    replacementText: result.text,
    font: result.font,
    size: result.size,
    color: result.color,
    effects: result.effects,
    link: result.link,
  );
}

/// Applies a classified markup [action] (`expunged`, `corrupted`, or
/// `auto_mask`) to [snapshot], returning the updated [TextEditingValue] if applied.
Future<TextEditingValue?> showCodexClassifyActionDialog(
  BuildContext context, {
  required TextEditingValue snapshot,
  required String action,
}) async {
  if (action == 'auto_mask') {
    final sel = snapshot.selection;
    final hasSelection = sel.isValid && !sel.isCollapsed;
    final selectedHint =
        hasSelection && sel.end <= snapshot.text.length
            ? CodexMarkup.stripTags(
                snapshot.text.substring(sel.start, sel.end),
              ).trim()
            : '';
    final res = await showDialog<
      ({
        String target,
        CodexTextEffect effect,
        bool caseSensitive,
        bool wholeChapter,
      })
    >(
      context: context,
      builder: (_) => _ClassifiedLetterMaskDialog(
        sourceValue: snapshot,
        hasSelection: hasSelection,
        initialTarget: selectedHint,
      ),
    );
    if (res == null || res.target.isEmpty) return null;
    final scoped = res.wholeChapter
        ? TextEditingValue(
            text: snapshot.text,
            selection: const TextSelection.collapsed(offset: 0),
          )
        : snapshot;
    return CodexMarkup.wrapOccurrences(
      scoped,
      target: res.target,
      effect: res.effect,
      caseSensitive: res.caseSensitive,
    );
  }

  final effect = CodexTextEffect.fromTag(action);
  if (effect == null) return null;
  final active = Set<CodexTextEffect>.of(
    CodexMarkup.activeEffectsAtSelection(snapshot),
  );
  active.removeWhere((e) => e.isClassified && e != effect);
  active.add(effect);
  final ordered = CodexTextEffect.values
      .where(active.contains)
      .map((e) => e.tagValue)
      .join(',');
  return CodexMarkup.applySingleOrReplaceTag(
    snapshot,
    tagName: 'fx',
    tagValue: ordered,
    placeholder: effect == CodexTextEffect.expunged ? 'EXPUNGED' : 'CORRUPTED',
  );
}

class ChapterComposer extends StatefulWidget {
  const ChapterComposer({
    super.key,
    required this.controller,
    this.baseFontSize = 17.0,
    this.headerLabel = 'Discoverer POV chapter',
    this.isFullscreen = false,
    this.compactKeyboard,
    this.onToggleFullscreen,
  });

  final CodexMarkupEditingController controller;
  final double baseFontSize;
  final String headerLabel;
  final bool isFullscreen;
  final bool? compactKeyboard;
  final VoidCallback? onToggleFullscreen;

  @override
  State<ChapterComposer> createState() => _ChapterComposerState();
}

class _ChapterComposerState extends State<ChapterComposer> {
  static const _defaultTagSentinel = '_default';
  final _editorFocusNode = FocusNode();
  bool _previewMode = false;
  TextEditingValue? _lastNonCollapsedValue;
  TextEditingValue? _pendingSelectionValue;
  String _selectedHintSnippet = '';
  bool _hasBrokenMarkup = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    _syncSelectionSnapshot();
  }

  @override
  void didUpdateWidget(covariant ChapterComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
      _lastNonCollapsedValue = null;
      _pendingSelectionValue = null;
      _syncSelectionSnapshot();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _editorFocusNode.dispose();
    super.dispose();
  }

  void _syncSelectionSnapshot() {
    final val = widget.controller.value;
    _hasBrokenMarkup = CodexMarkup.hasBrokenTags(val.text);
    final sel = val.selection;
    if (sel.isValid && !sel.isCollapsed && sel.end <= val.text.length) {
      _lastNonCollapsedValue = val;
      final plain = CodexMarkup.stripTags(
        val.text.substring(sel.start, sel.end),
      ).trim();
      _selectedHintSnippet = plain;
    } else {
      if (_lastNonCollapsedValue != null &&
          _lastNonCollapsedValue!.text != val.text) {
        _lastNonCollapsedValue = null;
      }
      if (_editorFocusNode.hasFocus) {
        _lastNonCollapsedValue = null;
        _selectedHintSnippet = '';
      }
    }
  }

  void _handleControllerChanged() {
    final prevSnippet = _selectedHintSnippet;
    final prevBroken = _hasBrokenMarkup;
    _syncSelectionSnapshot();
    if (mounted &&
        (prevSnippet != _selectedHintSnippet ||
            prevBroken != _hasBrokenMarkup)) {
      setState(() {});
    }
  }

  void _repairBrokenMarkupTags() {
    final repaired = CodexMarkup.repairBrokenTags(widget.controller.text);
    if (repaired == widget.controller.text) return;
    _applyUpdatedValue(
      TextEditingValue(
        text: repaired,
        selection: TextSelection.collapsed(offset: repaired.length),
      ),
    );
    showCodexToast(context, 'Cleaned stray markup tags.');
  }

  /// Preserves the highlighted selection even if opening a menu or dialog
  /// unfocuses the TextField and collapses [TextEditingController.selection].
  TextEditingValue _captureActiveValue() {
    final current = widget.controller.value;
    final sel = current.selection;
    if (sel.isValid && !sel.isCollapsed && sel.end <= current.text.length) {
      _lastNonCollapsedValue = current;
      return current;
    }
    final pending = _pendingSelectionValue;
    if (pending != null &&
        pending.text == current.text &&
        pending.selection.isValid &&
        !pending.selection.isCollapsed) {
      return pending;
    }
    final cached = _lastNonCollapsedValue;
    if (cached != null &&
        cached.text == current.text &&
        cached.selection.isValid &&
        !cached.selection.isCollapsed) {
      return cached;
    }
    return current;
  }

  void _rememberPointerSelection() {
    final current = widget.controller.value;
    final sel = current.selection;
    if (sel.isValid && !sel.isCollapsed && sel.end <= current.text.length) {
      _pendingSelectionValue = current;
      _lastNonCollapsedValue = current;
    }
  }

  void _applyUpdatedValue(TextEditingValue next) {
    widget.controller.value = next;
    _pendingSelectionValue = null;
    if (next.selection.isValid && !next.selection.isCollapsed) {
      _lastNonCollapsedValue = next;
    }
    _editorFocusNode.requestFocus();
  }

  Future<void> _openFormatStudio() async {
    final snapshot = _captureActiveValue();
    final next = await showCodexFormatDialog(
      context,
      snapshot: snapshot,
      baseFontSize: widget.baseFontSize,
    );
    _pendingSelectionValue = null;
    if (next == null || !mounted) return;
    _applyUpdatedValue(next);
  }

  Future<void> _pickColor() async {
    final snapshot = _captureActiveValue();
    final enclosingColor = CodexMarkup.findEnclosingTag(snapshot, 'color');
    final initialColor = enclosingColor == null
        ? null
        : CodexMarkup.tryParseColor(enclosingColor.value);
    final enclosingFont = CodexMarkup.findEnclosingTag(snapshot, 'font');
    final enclosingSize = CodexMarkup.findEnclosingTag(snapshot, 'size');

    final result = await showCodexColorPickerDialog(
      context,
      initialColor: initialColor ?? context.codex.accent,
      title: 'PAINT TEXT COLOR',
      subtitle: 'Pick a Codex swatch or tune custom RGB / Hex ink.',
      previewBuilder: (color) {
        var inner = 'Painted arcane ink';
        if (enclosingSize != null) {
          final scale = CodexTextScale.fromTag(enclosingSize.value);
          if (scale != null) {
            inner = '[size=${scale.tagValue}]$inner[/size]';
          }
        }
        if (enclosingFont != null) {
          final font = CodexFontFamily.fromTag(enclosingFont.value);
          if (font != null) {
            inner = '[font=${font.tagValue}]$inner[/font]';
          }
        }
        final hex = CodexMarkup.formatColorHex(color);
        return CodexRichText(
          content: '[color=$hex]$inner[/color]',
          baseFontSize: widget.baseFontSize,
        );
      },
    );
    _pendingSelectionValue = null;
    if (result == null || !mounted) return;

    final tagValue =
        result.color == null ? null : CodexMarkup.formatColorHex(result.color!);
    _applyUpdatedValue(
      CodexMarkup.applySingleOrReplaceTag(
        snapshot,
        tagName: 'color',
        tagValue: tagValue,
      ),
    );
  }

  Future<void> _pickEffects() async {
    final snapshot = _captureActiveValue();
    final initialEffects = CodexMarkup.activeEffectsAtSelection(snapshot);
    final enclosingFont = CodexMarkup.findEnclosingTag(snapshot, 'font');
    final enclosingSize = CodexMarkup.findEnclosingTag(snapshot, 'size');
    final enclosingColor = CodexMarkup.findEnclosingTag(snapshot, 'color');

    final picked = await showDialog<Set<CodexTextEffect>>(
      context: context,
      builder: (_) => _EffectsPickerDialog(
        initialEffects: initialEffects,
        previewFont: enclosingFont == null
            ? null
            : CodexFontFamily.fromTag(enclosingFont.value),
        previewScale: enclosingSize == null
            ? null
            : CodexTextScale.fromTag(enclosingSize.value),
        previewColor: enclosingColor == null
            ? null
            : CodexMarkup.tryParseColor(enclosingColor.value),
        baseFontSize: widget.baseFontSize,
      ),
    );
    _pendingSelectionValue = null;
    if (picked == null || !mounted) return;

    final tagValue = picked.isEmpty
        ? null
        : picked.map((e) => e.tagValue).join(',');
    _applyUpdatedValue(
      CodexMarkup.applySingleOrReplaceTag(
        snapshot,
        tagName: 'fx',
        tagValue: tagValue,
      ),
    );
  }

  Future<void> _applyClassifiedAction(String action) async {
    final snapshot = _captureActiveValue();
    final next = await showCodexClassifyActionDialog(
      context,
      snapshot: snapshot,
      action: action,
    );
    _pendingSelectionValue = null;
    if (next == null || !mounted) return;
    _applyUpdatedValue(next);
  }

  Future<void> _insertLogLink() async {
    final snapshot = _captureActiveValue();
    final picked = await showCodexLogPickerSheet(context);
    _pendingSelectionValue = null;
    if (picked == null || !mounted) return;
    final divKey = picked.division.firestoreCollection ?? 'artifacts';
    _applyUpdatedValue(
      CodexMarkup.applyTagToSelection(
        snapshot,
        openTag: '[link=$divKey:${picked.id}]',
        closeTag: '[/link]',
        placeholder: picked.title,
      ),
    );
  }

  String _formatPillLabel() {
    if (_selectedHintSnippet.isEmpty) return '✦ Format';
    final compact = _selectedHintSnippet.replaceAll(RegExp(r'\s+'), ' ');
    final preview =
        compact.length > 16 ? '${compact.substring(0, 15)}…' : compact;
    return '✦ Format "$preview"';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final hasHighlighted = _selectedHintSnippet.isNotEmpty;
    final compactKeyboard =
        widget.compactKeyboard ??
        (MediaQuery.viewInsetsOf(context).bottom > 0 &&
            MediaQuery.sizeOf(context).width < 720);

    final editorField = TextField(
      controller: widget.controller,
      focusNode: _editorFocusNode,
      expands: widget.isFullscreen,
      minLines: widget.isFullscreen ? null : 10,
      maxLines: widget.isFullscreen ? null : 18,
      autofocus: widget.isFullscreen,
      textAlignVertical:
          widget.isFullscreen ? TextAlignVertical.top : TextAlignVertical.center,
      style: CodexTypography.textArea(p.textPrimary),
      decoration: const InputDecoration(
        hintText:
            'Write in the first person, as the discoverer… Highlight any phrase to auto-fill ✦ Format or apply Font, Size, Effects, or Link Log.',
      ),
    );

    final previewCard = CodexSectionCard(
      padding: const EdgeInsets.all(14),
      child: widget.controller.text.trim().isEmpty
          ? Text(
              'Nothing transcribed yet. Switch to Write to compose your chapter.',
              style: CodexTypography.body(p.textMuted),
            )
          : CodexRichText(
              content: widget.controller.text,
              baseFontSize: widget.baseFontSize,
              onLinkTap: (link) => showCodexToast(
                context,
                'Links to ${link.division.label} (${link.entryId})',
              ),
            ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                widget.headerLabel,
                style: CodexTypography.chip(p.textMuted),
              ),
            ),
            CodexIconPillButton(
              label: 'Write',
              active: !_previewMode,
              compact: compactKeyboard,
              onTap: () => setState(() => _previewMode = false),
            ),
            const SizedBox(width: 6),
            CodexIconPillButton(
              label: 'Preview',
              active: _previewMode,
              compact: compactKeyboard,
              onTap: () => setState(() => _previewMode = true),
            ),
            if (widget.onToggleFullscreen != null && !widget.isFullscreen) ...[
              const SizedBox(width: 6),
              CodexIconPillButton(
                label: '⤢ Fullscreen',
                compact: compactKeyboard,
                onTap: widget.onToggleFullscreen!,
              ),
            ],
          ],
        ),
        SizedBox(height: compactKeyboard ? 6 : 8),
        if (!_previewMode) ...[
          if (!compactKeyboard) ...[
            _buildFormattingToolbar(
              context,
              p: p,
              hasHighlighted: hasHighlighted,
              compact: false,
            ),
            const SizedBox(height: 8),
          ],
          if (widget.isFullscreen) Expanded(child: editorField) else editorField,
          if (compactKeyboard) ...[
            const SizedBox(height: 6),
            _buildFormattingToolbar(
              context,
              p: p,
              hasHighlighted: hasHighlighted,
              compact: true,
            ),
          ] else ...[
            const SizedBox(height: 6),
            Text(
              'Tip: Highlight words and tap ✦ Format to set Font, Size, Color, Effects & Link together at once.',
              style: CodexTypography.metadata(p.textMuted),
            ),
          ],
        ] else if (widget.isFullscreen)
          Expanded(
            child: SingleChildScrollView(
              child: previewCard,
            ),
          )
        else
          previewCard,
      ],
    );
  }

  Widget _buildFormattingToolbar(
    BuildContext context, {
    required CodexPalette p,
    required bool hasHighlighted,
    required bool compact,
  }) {
    final controls = <Widget>[
      CodexIconPillButton(
        label: _formatPillLabel(),
        active: hasHighlighted,
        compact: compact,
        onTap: _openFormatStudio,
      ),
      _ToolbarMenuPill<String>(
        label: 'Font',
        compact: compact,
        items: [
          PopupMenuItem(
            value: _defaultTagSentinel,
            child: Text(
              'Default (Reset)',
              style: CodexTypography.body(p.textMuted),
            ),
          ),
          for (final f in CodexFontFamily.values)
            PopupMenuItem(
              value: f.tagValue,
              child: Text(
                f.label,
                style: f.toTextStyle(p.textPrimary, fontSize: 15),
              ),
            ),
        ],
        onSelected: (v) {
          final snapshot = _captureActiveValue();
          _applyUpdatedValue(
            CodexMarkup.applySingleOrReplaceTag(
              snapshot,
              tagName: 'font',
              tagValue: v == _defaultTagSentinel ? null : v,
            ),
          );
        },
      ),
      _ToolbarMenuPill<String>(
        label: 'Size',
        compact: compact,
        items: [
          PopupMenuItem(
            value: _defaultTagSentinel,
            child: Text(
              'Default (Reset)',
              style: CodexTypography.body(p.textMuted),
            ),
          ),
          for (final s in CodexTextScale.values)
            PopupMenuItem(
              value: s.tagValue,
              child: Text(s.label, style: CodexTypography.body(p.textPrimary)),
            ),
        ],
        onSelected: (v) {
          final snapshot = _captureActiveValue();
          _applyUpdatedValue(
            CodexMarkup.applySingleOrReplaceTag(
              snapshot,
              tagName: 'size',
              tagValue: v == _defaultTagSentinel ? null : v,
            ),
          );
        },
      ),
      CodexIconPillButton(
        label: '🎨 Color',
        compact: compact,
        onTap: _pickColor,
      ),
      CodexIconPillButton(
        label: '✦ Effects',
        compact: compact,
        onTap: _pickEffects,
      ),
      if (_hasBrokenMarkup)
        CodexIconPillButton(
          label: '⚠ Fix Tags',
          active: true,
          compact: compact,
          onTap: _repairBrokenMarkupTags,
        ),
      _ToolbarMenuPill<String>(
        label: '🔒 Classify',
        compact: compact,
        items: [
          PopupMenuItem(
            value: 'expunged',
            child: Text(
              'Data Expunged (Lv.5+)',
              style: CodexTypography.body(p.danger),
            ),
          ),
          PopupMenuItem(
            value: 'corrupted',
            child: Text(
              'Data Corrupted (Lv.5+)',
              style: CodexTypography.body(AnomalyClass.cursed.color),
            ),
          ),
          PopupMenuItem(
            value: 'auto_mask',
            child: Text(
              'Mask Specific Letters…',
              style: CodexTypography.body(p.accent),
            ),
          ),
        ],
        onSelected: _applyClassifiedAction,
      ),
      CodexIconPillButton(
        label: '🔗 Link Log',
        compact: compact,
        onTap: _insertLogLink,
      ),
    ];

    return Listener(
      onPointerDown: (_) => _rememberPointerSelection(),
      child: compact
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < controls.length; i++) ...[
                    if (i > 0) const SizedBox(width: 5),
                    controls[i],
                  ],
                ],
              ),
            )
          : Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: controls,
            ),
    );
  }
}

class _CompositeFormatResult {
  const _CompositeFormatResult({
    required this.text,
    this.font,
    this.size,
    this.color,
    this.effects = const {},
    this.link,
  });

  final String text;
  final CodexFontFamily? font;
  final CodexTextScale? size;
  final Color? color;
  final Set<CodexTextEffect> effects;
  final CodexLogLink? link;
}

class _FormatSelectionDialog extends StatefulWidget {
  const _FormatSelectionDialog({
    required this.initialText,
    required this.initialFont,
    required this.initialSize,
    required this.initialColor,
    required this.initialEffects,
    required this.initialLink,
    required this.baseFontSize,
  });

  final String initialText;
  final CodexFontFamily? initialFont;
  final CodexTextScale? initialSize;
  final Color? initialColor;
  final Set<CodexTextEffect> initialEffects;
  final CodexLogLink? initialLink;
  final double baseFontSize;

  @override
  State<_FormatSelectionDialog> createState() => _FormatSelectionDialogState();
}

class _FormatSelectionDialogState extends State<_FormatSelectionDialog> {
  late final TextEditingController _textCtrl = TextEditingController(
    text: widget.initialText,
  );
  late CodexFontFamily? _font = widget.initialFont;
  late CodexTextScale? _size = widget.initialSize;
  late Color? _color = widget.initialColor;
  late final Set<CodexTextEffect> _effects = Set.of(widget.initialEffects);
  late CodexLogLink? _link = widget.initialLink;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  String _buildPreviewMarkup() {
    final raw = _textCtrl.text.trim().isEmpty
        ? 'Highlighted words preview'
        : _textCtrl.text;
    final sample = TextEditingValue(
      text: raw,
      selection: TextSelection(baseOffset: 0, extentOffset: raw.length),
    );
    return CodexMarkup.applyCompositeFormatting(
      sample,
      replacementText: raw,
      font: _font,
      size: _size,
      color: _color,
      effects: _effects,
      link: _link,
    ).text;
  }

  Future<void> _pickCustomColor() async {
    final res = await showCodexColorPickerDialog(
      context,
      initialColor: _color ?? context.codex.accent,
      title: 'CUSTOM INK COLOR',
      subtitle: 'Tune custom RGB / Hex ink for the selected phrase.',
    );
    if (res == null || !mounted) return;
    setState(() => _color = res.color);
  }

  Future<void> _pickLink() async {
    final picked = await showCodexLogPickerSheet(context);
    if (picked == null || !mounted) return;
    setState(
      () => _link = CodexLogLink(division: picked.division, entryId: picked.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;

    final dialogMaxHeight =
        (MediaQuery.sizeOf(context).height * 0.88).clamp(360.0, 760.0);

    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 540, maxHeight: dialogMaxHeight),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FORMAT SELECTION',
                          style: CodexTypography.dossierTitle(p.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Highlighted words fill in automatically—apply Font, Size, Color, Effects & Link together.',
                          style: CodexTypography.metadata(p.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: p.textMuted, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'TARGET WORDS',
                        style: CodexTypography.artifactId(p.accent),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _textCtrl,
                        minLines: 1,
                        maxLines: 3,
                        onChanged: (_) => setState(() {}),
                        style: CodexTypography.body(p.textPrimary),
                        decoration: const InputDecoration(
                          hintText:
                              'Enter or edit the words to style…',
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'FONT',
                        style: CodexTypography.artifactId(p.accent),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          CodexChip(
                            label: 'Default',
                            selected: _font == null,
                            onTap: () => setState(() => _font = null),
                          ),
                          for (final f in CodexFontFamily.values)
                            CodexChip(
                              label: f.label,
                              selected: _font == f,
                              onTap: () => setState(() => _font = f),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'SIZE',
                        style: CodexTypography.artifactId(p.accent),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          CodexChip(
                            label: 'Default',
                            selected: _size == null,
                            onTap: () => setState(() => _size = null),
                          ),
                          for (final s in CodexTextScale.values)
                            CodexChip(
                              label: s.label,
                              selected: _size == s,
                              onTap: () => setState(() => _size = s),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'INK COLOR',
                        style: CodexTypography.artifactId(p.accent),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          CodexChip(
                            label: 'Default',
                            selected: _color == null,
                            onTap: () => setState(() => _color = null),
                          ),
                          for (final swatch in CodexMarkup.namedColors)
                            CodexChip(
                              label: swatch.name,
                              dotColor: swatch.color,
                              selected: _color?.toARGB32() ==
                                  swatch.color.toARGB32(),
                              onTap: () => setState(() => _color = swatch.color),
                            ),
                          CodexIconPillButton(
                            label: _color == null ? '🎨 Custom' : '🎨 Custom (${CodexMarkup.formatColorHex(_color!)})',
                            active: _color != null &&
                                !CodexMarkup.namedColors.any(
                                  (s) => s.color.toARGB32() == _color!.toARGB32(),
                                ),
                            onTap: _pickCustomColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _EffectGroupChips(
                        selected: _effects,
                        onToggle: (fx) => setState(() {
                          if (!_effects.remove(fx)) _effects.add(fx);
                        }),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'CROSS-LOG LINK',
                        style: CodexTypography.artifactId(p.accent),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          CodexIconPillButton(
                            label: _link == null
                                ? '🔗 Attach Log Link'
                                : '🔗 ${_link!.division.label}: ${_link!.entryId}',
                            active: _link != null,
                            onTap: _pickLink,
                          ),
                          if (_link != null)
                            CodexIconPillButton(
                              label: 'Remove Link',
                              onTap: () => setState(() => _link = null),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _BoundedRichPreviewCard(
                content: _buildPreviewMarkup(),
                baseFontSize: widget.baseFontSize,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CodexButton(
                      label: 'Clear Styles',
                      filled: false,
                      mutedOutline: true,
                      onTap: () => Navigator.of(context).pop(
                        _CompositeFormatResult(text: _textCtrl.text),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CodexButton(
                      label: 'Apply Styles',
                      onTap: () => Navigator.of(context).pop(
                        _CompositeFormatResult(
                          text: _textCtrl.text,
                          font: _font,
                          size: _size,
                          color: _color,
                          effects: Set.of(_effects),
                          link: _link,
                        ),
                      ),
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

class _EffectsPickerDialog extends StatefulWidget {
  const _EffectsPickerDialog({
    required this.initialEffects,
    required this.previewFont,
    required this.previewScale,
    required this.previewColor,
    required this.baseFontSize,
  });

  final Set<CodexTextEffect> initialEffects;
  final CodexFontFamily? previewFont;
  final CodexTextScale? previewScale;
  final Color? previewColor;
  final double baseFontSize;

  @override
  State<_EffectsPickerDialog> createState() => _EffectsPickerDialogState();
}

class _EffectsPickerDialogState extends State<_EffectsPickerDialog> {
  late final Set<CodexTextEffect> _selected = Set.of(widget.initialEffects);

  String _buildPreviewMarkup() {
    var inner = 'Sample arcane prose';
    if (widget.previewScale != null) {
      inner = '[size=${widget.previewScale!.tagValue}]$inner[/size]';
    }
    if (widget.previewFont != null) {
      inner = '[font=${widget.previewFont!.tagValue}]$inner[/font]';
    }
    if (widget.previewColor != null) {
      inner =
          '[color=${CodexMarkup.formatColorHex(widget.previewColor!)}]$inner[/color]';
    }
    if (_selected.isNotEmpty) {
      final fx = _selected.map((e) => e.tagValue).join(',');
      inner = '[fx=$fx]$inner[/fx]';
    }
    return inner;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;

    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'STACK TEXT EFFECTS',
                style: CodexTypography.dossierTitle(p.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Combine static & dynamic effects on the selected phrase.',
                style: CodexTypography.metadata(p.textMuted),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: _EffectGroupChips(
                    selected: _selected,
                    onToggle: (fx) => setState(() {
                      if (!_selected.remove(fx)) _selected.add(fx);
                    }),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _BoundedRichPreviewCard(
                content: _buildPreviewMarkup(),
                baseFontSize: widget.baseFontSize,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: CodexButton(
                      label: 'Clear',
                      filled: false,
                      mutedOutline: true,
                      onTap: () => Navigator.of(context).pop(<CodexTextEffect>{}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CodexButton(
                      label: 'Apply Effects',
                      onTap: () => Navigator.of(context).pop(_selected),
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

class _BoundedRichPreviewCard extends StatelessWidget {
  const _BoundedRichPreviewCard({
    required this.content,
    required this.baseFontSize,
  });

  final String content;
  final double baseFontSize;

  @override
  Widget build(BuildContext context) {
    return CodexSectionCard(
      padding: const EdgeInsets.all(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 112),
        child: SingleChildScrollView(
          child: CodexRichText(
            content: content,
            baseFontSize: baseFontSize,
          ),
        ),
      ),
    );
  }
}

class _EffectGroupChips extends StatelessWidget {
  const _EffectGroupChips({
    required this.selected,
    required this.onToggle,
  });

  final Set<CodexTextEffect> selected;
  final ValueChanged<CodexTextEffect> onToggle;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final staticEffects = CodexTextEffect.values.where(
      (e) => e.isStatic && !e.isClassified,
    );
    final dynamicEffects = CodexTextEffect.values.where(
      (e) => !e.isStatic && !e.isClassified,
    );
    final classifiedEffects = CodexTextEffect.values.where(
      (e) => e.isClassified,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('STATIC EFFECTS', style: CodexTypography.artifactId(p.accent)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final fx in staticEffects)
              CodexChip(
                label: fx.label,
                selected: selected.contains(fx),
                onTap: () => onToggle(fx),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'DYNAMIC & CIPHER EFFECTS',
          style: CodexTypography.artifactId(p.accent),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final fx in dynamicEffects)
              CodexChip(
                label: fx.label,
                selected: selected.contains(fx),
                onTap: () => onToggle(fx),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'CLASSIFIED · LEVEL 5+ REVEAL ONLY',
          style: CodexTypography.artifactId(p.danger),
        ),
        const SizedBox(height: 2),
        Text(
          'Only Level 5+ (Admin / Overseer) readers can reveal hidden letters.',
          style: CodexTypography.metadata(p.textMuted),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final fx in classifiedEffects)
              CodexChip(
                label: fx.label,
                dotColor: fx == CodexTextEffect.corrupted
                    ? AnomalyClass.cursed.color
                    : p.danger,
                selected: selected.contains(fx),
                onTap: () => onToggle(fx),
              ),
          ],
        ),
      ],
    );
  }
}

class _ClassifiedLetterMaskDialog extends StatefulWidget {
  const _ClassifiedLetterMaskDialog({
    required this.sourceValue,
    required this.hasSelection,
    this.initialTarget = '',
  });

  final TextEditingValue sourceValue;
  final bool hasSelection;
  final String initialTarget;

  @override
  State<_ClassifiedLetterMaskDialog> createState() =>
      _ClassifiedLetterMaskDialogState();
}

class _ClassifiedLetterMaskDialogState
    extends State<_ClassifiedLetterMaskDialog> {
  late final TextEditingController _targetCtrl = TextEditingController(
    text: widget.initialTarget,
  );
  CodexTextEffect _effect = CodexTextEffect.expunged;
  bool _caseSensitive = false;
  late bool _wholeChapter = !widget.hasSelection;

  @override
  void dispose() {
    _targetCtrl.dispose();
    super.dispose();
  }

  int _matchCount() {
    final target = _targetCtrl.text;
    if (target.isEmpty) return 0;
    final scoped = _wholeChapter
        ? TextEditingValue(
            text: widget.sourceValue.text,
            selection: const TextSelection.collapsed(offset: 0),
          )
        : widget.sourceValue;
    return CodexMarkup.countAutoMaskMatches(
      scoped,
      target: target,
      caseSensitive: _caseSensitive,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final count = _matchCount();

    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'MASK SPECIFIC LETTERS',
                style: CodexTypography.dossierTitle(p.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Automatically expunge or corrupt specific letters or words. Only Level 5+ can reveal them.',
                style: CodexTypography.metadata(p.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _targetCtrl,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                style: CodexTypography.body(p.textPrimary),
                decoration: const InputDecoration(
                  hintText: 'Specific letter(s) or word (e.g. a, Vance, 09)…',
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  CodexChip(
                    label: CodexTextEffect.expunged.label,
                    dotColor: p.danger,
                    selected: _effect == CodexTextEffect.expunged,
                    onTap: () =>
                        setState(() => _effect = CodexTextEffect.expunged),
                  ),
                  CodexChip(
                    label: CodexTextEffect.corrupted.label,
                    dotColor: AnomalyClass.cursed.color,
                    selected: _effect == CodexTextEffect.corrupted,
                    onTap: () =>
                        setState(() => _effect = CodexTextEffect.corrupted),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  CodexChip(
                    label: 'Match case',
                    selected: _caseSensitive,
                    onTap: () =>
                        setState(() => _caseSensitive = !_caseSensitive),
                  ),
                  if (widget.hasSelection)
                    CodexChip(
                      label: _wholeChapter
                          ? 'Scope: Whole chapter'
                          : 'Scope: Selected text',
                      selected: !_wholeChapter,
                      onTap: () =>
                          setState(() => _wholeChapter = !_wholeChapter),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                _targetCtrl.text.isEmpty
                    ? 'Enter specific letters or words to mask.'
                    : '$count matching occurrence${count == 1 ? '' : 's'} found',
                style: CodexTypography.metadata(
                  count > 0 ? p.accent : p.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: CodexButton(
                      label: 'Cancel',
                      filled: false,
                      mutedOutline: true,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CodexButton(
                      label: 'Mask ($count)',
                      onTap: count == 0
                          ? null
                          : () => Navigator.of(context).pop((
                              target: _targetCtrl.text,
                              effect: _effect,
                              caseSensitive: _caseSensitive,
                              wholeChapter: _wholeChapter,
                            )),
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

/// Opens a dialog to rename a section or memorandum heading, disposing the
/// internal [TextEditingController] cleanly after the close animation ends.
Future<String?> showCodexRenameDialog(
  BuildContext context, {
  required String currentCustomTitle,
  required String defaultLabel,
  String dialogTitle = 'CUSTOMIZE SECTION TITLE',
}) => showDialog<String?>(
  context: context,
  builder: (_) => _RenameTextDialog(
    initialTitle: currentCustomTitle,
    defaultLabel: defaultLabel,
    dialogTitle: dialogTitle,
  ),
);

class _RenameTextDialog extends StatefulWidget {
  const _RenameTextDialog({
    required this.initialTitle,
    required this.defaultLabel,
    required this.dialogTitle,
  });

  final String initialTitle;
  final String defaultLabel;
  final String dialogTitle;

  @override
  State<_RenameTextDialog> createState() => _RenameTextDialogState();
}

class _RenameTextDialogState extends State<_RenameTextDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.initialTitle,
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.dialogTitle,
                style: CodexTypography.dossierTitle(p.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                'Rename "${widget.defaultLabel}" for this log, or reset to default.',
                style: CodexTypography.metadata(p.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ctrl,
                autofocus: true,
                style: CodexTypography.body(p.textPrimary),
                decoration: InputDecoration(
                  hintText: 'Default: ${widget.defaultLabel}',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: CodexButton(
                      label: 'Reset Default',
                      filled: false,
                      mutedOutline: true,
                      onTap: () => Navigator.of(context).pop(''),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CodexButton(
                      label: 'Save Title',
                      onTap: () => Navigator.of(context).pop(_ctrl.text),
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

/// Compact inline rich-markup field with Style/Effects, Classify (Lv.5+),
/// and optional live Preview toggle shared across Description, Recovery,
/// Memorandums, and Illustration Captions.
class CodexMarkupField extends StatefulWidget {
  const CodexMarkupField({
    super.key,
    required this.controller,
    required this.baseFontSize,
    required this.minLines,
    required this.maxLines,
    required this.hintText,
    required this.textStyle,
    this.toolbarKey,
    this.previewMode = false,
    this.onTogglePreview,
  });

  final CodexMarkupEditingController controller;
  final double baseFontSize;
  final int minLines;
  final int maxLines;
  final String hintText;
  final TextStyle textStyle;
  final GlobalKey? toolbarKey;
  final bool previewMode;
  final VoidCallback? onTogglePreview;

  @override
  State<CodexMarkupField> createState() => _CodexMarkupFieldState();
}

class _CodexMarkupFieldState extends State<CodexMarkupField> {
  final FocusNode _focusNode = FocusNode();
  TextEditingValue? _savedSelection;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _capturePointerSelection() {
    final val = widget.controller.value;
    if (val.selection.isValid && !val.selection.isCollapsed) {
      _savedSelection = val;
    }
  }

  TextEditingValue _activeSnapshot() {
    final cur = widget.controller.value;
    if (cur.selection.isValid && !cur.selection.isCollapsed) {
      return cur;
    }
    final cached = _savedSelection;
    if (cached != null &&
        cached.text == cur.text &&
        cached.selection.isValid &&
        !cached.selection.isCollapsed) {
      return cached;
    }
    return cur;
  }

  void _commitValue(TextEditingValue next) {
    widget.controller.value = next;
    _savedSelection = null;
    _focusNode.requestFocus();
  }

  Future<void> _openStyleDialog() async {
    final next = await showCodexFormatDialog(
      context,
      snapshot: _activeSnapshot(),
      baseFontSize: widget.baseFontSize,
    );
    _savedSelection = null;
    if (next == null || !mounted) return;
    _commitValue(next);
  }

  Future<void> _runClassify(String action) async {
    final next = await showCodexClassifyActionDialog(
      context,
      snapshot: _activeSnapshot(),
      action: action,
    );
    _savedSelection = null;
    if (next == null || !mounted) return;
    _commitValue(next);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final compactKeyboard =
        MediaQuery.viewInsetsOf(context).bottom > 0 &&
        MediaQuery.sizeOf(context).width < 720;
    final toolbarItems = <Widget>[
      if (!widget.previewMode) ...[
        CodexIconPillButton(
          label: '✦ Style & Effects',
          compact: compactKeyboard,
          onTap: _openStyleDialog,
        ),
        PopupMenuButton<String>(
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: p.border),
          ),
          onSelected: _runClassify,
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'expunged',
              child: Text(
                'Data Expunged (Lv.5+)',
                style: CodexTypography.body(p.danger),
              ),
            ),
            PopupMenuItem(
              value: 'corrupted',
              child: Text(
                'Data Corrupted (Lv.5+)',
                style: CodexTypography.body(AnomalyClass.cursed.color),
              ),
            ),
            PopupMenuItem(
              value: 'auto_mask',
              child: Text(
                'Mask Specific Letters…',
                style: CodexTypography.body(p.accent),
              ),
            ),
          ],
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compactKeyboard ? 8 : 10,
              vertical: compactKeyboard ? 4 : 5,
            ),
            decoration: BoxDecoration(
              color: p.surface.withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.border),
            ),
            child: Text(
              '🔒 Classify ▾',
              style: CodexTypography.chip(p.textPrimary),
            ),
          ),
        ),
      ],
      if (widget.onTogglePreview != null)
        CodexIconPillButton(
          label: widget.previewMode ? 'Edit text' : 'Preview Ink',
          active: widget.previewMode,
          compact: compactKeyboard,
          onTap: widget.onTogglePreview!,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Listener(
          key: widget.toolbarKey,
          onPointerDown: (_) => _capturePointerSelection(),
          child: compactKeyboard
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < toolbarItems.length; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        toolbarItems[i],
                      ],
                    ],
                  ),
                )
              : Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: toolbarItems,
                ),
        ),
        SizedBox(height: compactKeyboard ? 6 : 8),
        if (widget.previewMode)
          CodexSectionCard(
            padding: const EdgeInsets.all(12),
            child: widget.controller.text.trim().isEmpty
                ? Text(
                    'Nothing entered yet.',
                    style: CodexTypography.body(p.textMuted),
                  )
                : CodexRichText(
                    content: widget.controller.text,
                    baseFontSize: widget.baseFontSize,
                  ),
          )
        else
          TextField(
            controller: widget.controller,
            focusNode: _focusNode,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            style: widget.textStyle,
            decoration: InputDecoration(hintText: widget.hintText),
          ),
      ],
    );
  }
}

class _ToolbarMenuPill<T> extends StatelessWidget {
  const _ToolbarMenuPill({
    required this.label,
    required this.items,
    required this.onSelected,
    this.compact = false,
  });

  final String label;
  final List<PopupMenuEntry<T>> items;
  final ValueChanged<T> onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return PopupMenuButton<T>(
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: p.border),
      ),
      onSelected: onSelected,
      itemBuilder: (_) => items,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 11,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: p.surface.withValues(alpha: 0.86),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: compact
                  ? CodexTypography.chip(p.textPrimary)
                  : CodexTypography.body(p.textPrimary),
            ),
            SizedBox(width: compact ? 2 : 4),
            Icon(
              Icons.arrow_drop_down,
              size: compact ? 14 : 16,
              color: p.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
