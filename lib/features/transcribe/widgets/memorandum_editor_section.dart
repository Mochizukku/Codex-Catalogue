import 'package:material_ui/material_ui.dart';
import '../../../core/markup/codex_markup_controller.dart';
import '../../../core/theme/codex_theme.dart';
import '../../../core/theme/codex_tokens.dart';
import '../../../widgets/codex_ambient_shell.dart';
import '../../../widgets/codex_components.dart';
import 'chapter_composer.dart';

/// Shared multi-box rich-markup Memorandum editor for Transcribe with custom
/// titles, show/hide toggle, Level 5+ classification, and inline preview.
class MemorandumEditorSection extends StatefulWidget {
  const MemorandumEditorSection({
    super.key,
    required this.controllers,
    required this.onAdd,
    required this.onRemove,
    this.onFullscreen,
    this.sectionTitle = 'MEMORANDUMS',
    this.itemTitleForIndex,
    this.hidden = false,
    this.onRenameSection,
    this.onRenameItem,
    this.onToggleHidden,
    this.baseFontSize = 15.0,
  });

  final List<CodexMarkupEditingController> controllers;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;
  final ValueChanged<int>? onFullscreen;
  final String sectionTitle;
  final String Function(int index)? itemTitleForIndex;
  final bool hidden;
  final VoidCallback? onRenameSection;
  final ValueChanged<int>? onRenameItem;
  final VoidCallback? onToggleHidden;
  final double baseFontSize;

  @override
  State<MemorandumEditorSection> createState() =>
      _MemorandumEditorSectionState();
}

class _MemorandumEditorSectionState extends State<MemorandumEditorSection> {
  final Set<int> _previewIndices = {};

  void _togglePreview(int index) {
    setState(() {
      if (!_previewIndices.remove(index)) {
        _previewIndices.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return RepaintBoundary(
      child: CodexSectionCard(
        padding: const EdgeInsets.all(16),
        showGlow: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.sectionTitle,
                        style: CodexTypography.artifactId(
                          widget.hidden ? p.textMuted : p.accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Updates or extended scope from Agents, Interviews, The Sages research, or status — each box publishes separately.',
                        style: CodexTypography.metadata(p.textMuted),
                      ),
                    ],
                  ),
                ),
                if (widget.onRenameSection != null)
                  IconButton(
                    tooltip: 'Rename Memorandums',
                    visualDensity: VisualDensity.compact,
                    iconSize: 17,
                    color: p.textMuted,
                    onPressed: widget.onRenameSection,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                if (widget.onToggleHidden != null)
                  IconButton(
                    tooltip: widget.hidden
                        ? 'Show Memorandums'
                        : 'Hide Memorandums',
                    visualDensity: VisualDensity.compact,
                    iconSize: 18,
                    color: widget.hidden ? p.textMuted : p.accent,
                    onPressed: widget.onToggleHidden,
                    icon: Icon(
                      widget.hidden
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                if (!widget.hidden) ...[
                  const SizedBox(width: 4),
                  CodexIconPillButton(
                    label: '＋ Add Memorandum',
                    active: true,
                    onTap: widget.onAdd,
                  ),
                ],
              ],
            ),
            if (widget.hidden) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Memorandums hidden from readers for this log.',
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ),
                  if (widget.onToggleHidden != null)
                    CodexIconPillButton(
                      label: 'Show',
                      onTap: widget.onToggleHidden!,
                    ),
                ],
              ),
            ] else if (widget.controllers.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (var i = 0; i < widget.controllers.length; i++) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.surface.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.itemTitleForIndex?.call(i) ??
                                  'MEMORANDUM ${(i + 1).toString().padLeft(2, '0')}',
                              style: CodexTypography.chip(p.accent),
                            ),
                          ),
                          if (widget.onRenameItem != null) ...[
                            IconButton(
                              tooltip: 'Rename memorandum ${i + 1}',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              iconSize: 15,
                              color: p.textMuted,
                              onPressed: () => widget.onRenameItem!(i),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (widget.onFullscreen != null) ...[
                            IconButton(
                              tooltip: 'Open memorandum ${i + 1} fullscreen',
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                              iconSize: 16,
                              color: p.textPrimary,
                              onPressed: () => widget.onFullscreen!(i),
                              icon: const Icon(Icons.open_in_full),
                            ),
                            const SizedBox(width: 8),
                          ],
                          IconButton(
                            tooltip: 'Remove memorandum ${i + 1}',
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            iconSize: 16,
                            color: p.textMuted,
                            onPressed: () => widget.onRemove(i),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      CodexMarkupField(
                        controller: widget.controllers[i],
                        baseFontSize: widget.baseFontSize,
                        minLines: 4,
                        maxLines: 10,
                        hintText:
                            'Enter agent report, interview transcript, The Sages research update, or status note…',
                        textStyle: CodexTypography.body(p.textPrimary),
                        previewMode: _previewIndices.contains(i),
                        onTogglePreview: () => _togglePreview(i),
                      ),
                    ],
                  ),
                ),
                if (i < widget.controllers.length - 1) const SizedBox(height: 10),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
