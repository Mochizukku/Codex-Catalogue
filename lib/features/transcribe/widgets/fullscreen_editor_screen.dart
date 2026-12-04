import 'package:material_ui/material_ui.dart';

import '../../../core/markup/codex_markup.dart';
import '../../../core/markup/codex_markup_controller.dart';
import '../../../core/theme/codex_theme.dart';
import '../../../core/theme/codex_tokens.dart';
import '../../../widgets/codex_ambient_shell.dart';
import '../../../widgets/codex_components.dart';
import 'chapter_composer.dart';

/// Opens a distraction-free fullscreen writing screen backed by the caller's
/// live [controller] so all edits remain synchronized immediately.
Future<void> openCodexFullscreenEditor(
  BuildContext context, {
  required String title,
  required TextEditingController controller,
  String? subtitle,
  String? hintText,
  TextStyle? textStyle,
  double baseFontSize = 17.0,
  String? richHeaderLabel,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    buildCodexSlideRoute<void>(
      CodexFullscreenEditorScreen(
        title: title,
        controller: controller,
        subtitle: subtitle,
        hintText: hintText,
        textStyle: textStyle,
        baseFontSize: baseFontSize,
        richHeaderLabel: richHeaderLabel,
      ),
    ),
  );
}

class CodexFullscreenEditorScreen extends StatelessWidget {
  const CodexFullscreenEditorScreen({
    super.key,
    required this.title,
    required this.controller,
    this.subtitle,
    this.hintText,
    this.textStyle,
    this.baseFontSize = 17.0,
    this.richHeaderLabel,
  });

  final String title;
  final TextEditingController controller;
  final String? subtitle;
  final String? hintText;
  final TextStyle? textStyle;
  final double baseFontSize;
  final String? richHeaderLabel;

  static int _countWords(String text) {
    final stripped = CodexMarkup.stripTags(text).trim();
    if (stripped.isEmpty) return 0;
    return stripped.split(RegExp(r'\s+')).length;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final markupCtrl =
        controller is CodexMarkupEditingController
            ? controller as CodexMarkupEditingController
            : null;
    final effectiveStyle = textStyle ?? CodexTypography.textArea(p.textPrimary);
    final compactKeyboard =
        MediaQuery.viewInsetsOf(context).bottom > 0 &&
        MediaQuery.sizeOf(context).width < 720;

    return Scaffold(
      backgroundColor: p.background,
      body: CodexAmbientBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  compactKeyboard ? 12 : 16,
                  compactKeyboard ? 6 : 14,
                  compactKeyboard ? 12 : 16,
                  compactKeyboard ? 6 : 16,
                ),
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
                                title.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: CodexTypography.screenTitle(
                                  p.textPrimary,
                                ).copyWith(letterSpacing: 1.2),
                              ),
                              const SizedBox(height: 2),
                              ValueListenableBuilder<TextEditingValue>(
                                valueListenable: controller,
                                builder: (context, val, _) {
                                  final words = _countWords(val.text);
                                  final chars = val.text.length;
                                  final counts =
                                      '$words ${words == 1 ? 'word' : 'words'} · $chars chars';
                                  final line = subtitle == null
                                      ? counts
                                      : '$subtitle · $counts';
                                  return Text(
                                    line,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: CodexTypography.metadata(p.textMuted),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        CodexIconPillButton(
                          label: '⤡ Done',
                          active: true,
                          compact: compactKeyboard,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    SizedBox(height: compactKeyboard ? 6 : 12),
                    Expanded(
                      child: markupCtrl != null
                          ? ChapterComposer(
                              controller: markupCtrl,
                              baseFontSize: baseFontSize,
                              headerLabel:
                                  richHeaderLabel ?? 'Discoverer POV chapter',
                              isFullscreen: true,
                              compactKeyboard: compactKeyboard,
                            )
                          : CodexSectionCard(
                              padding: const EdgeInsets.all(14),
                              showGlow: false,
                              child: TextField(
                                controller: controller,
                                expands: true,
                                maxLines: null,
                                minLines: null,
                                autofocus: true,
                                textAlignVertical: TextAlignVertical.top,
                                style: effectiveStyle,
                                decoration: InputDecoration(
                                  hintText: hintText,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
