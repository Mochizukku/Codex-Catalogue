import 'package:material_ui/material_ui.dart';
import '../core/markup/codex_markup.dart';
import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';
import 'codex_ambient_shell.dart';
import 'codex_rich_text.dart';

/// Displays published memorandums as individual bordered rich-text boxes.
class CodexMemorandumsList extends StatelessWidget {
  const CodexMemorandumsList({
    super.key,
    required this.memorandums,
    required this.accentColor,
    this.hidden = false,
    this.sectionTitles = const {},
    this.baseFontSize = 15.0,
    this.onLinkTap,
  });

  final List<String> memorandums;
  final Color accentColor;
  final bool hidden;
  final Map<String, String> sectionTitles;
  final double baseFontSize;
  final ValueChanged<CodexLogLink>? onLinkTap;

  @override
  Widget build(BuildContext context) {
    if (hidden) return const SizedBox.shrink();
    final entries = <({int index, String text})>[
      for (var i = 0; i < memorandums.length; i++)
        if (memorandums[i].trim().isNotEmpty)
          (index: i, text: memorandums[i].trim()),
    ];
    if (entries.isEmpty) return const SizedBox.shrink();

    final p = context.codex;
    final headerRaw = sectionTitles['memorandums']?.trim();
    final headerTitle =
        (headerRaw != null && headerRaw.isNotEmpty) ? headerRaw : 'MEMORANDUMS';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(
          headerTitle,
          style: CodexTypography.artifactId(p.accent),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < entries.length; i++) ...[
          CodexSectionCard(
            padding: const EdgeInsets.all(14),
            glowColor: accentColor,
            borderColor: accentColor.withValues(alpha: 0.45),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  () {
                    final custom =
                        sectionTitles['memorandum_${entries[i].index}']?.trim();
                    if (custom != null && custom.isNotEmpty) return custom;
                    return 'MEMORANDUM ${(i + 1).toString().padLeft(2, '0')}';
                  }(),
                  style: CodexTypography.badge(p.accent),
                ),
                const SizedBox(height: 6),
                CodexRichText(
                  content: entries[i].text,
                  baseFontSize: baseFontSize,
                  onLinkTap: onLinkTap,
                ),
              ],
            ),
          ),
          if (i < entries.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}
