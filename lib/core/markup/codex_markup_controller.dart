import 'package:material_ui/material_ui.dart';
import '../theme/codex_theme.dart';
import 'codex_markup.dart';

/// Highlights inline Codex markup tags gently while keeping cursor offsets 1:1
/// with the underlying plain string.
class CodexMarkupEditingController extends TextEditingController {
  CodexMarkupEditingController({super.text});

  static final _tagOrLinkPattern = RegExp(
    r'\[link=[^\]]+\](.*?)\[/link\]|\[/?(?:font|size|color|fx|link)(?:=[^\]]+)?\]',
    caseSensitive: false,
    dotAll: true,
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle = style ?? DefaultTextStyle.of(context).style;
    final p = context.codex;
    final raw = text;
    if (raw.isEmpty) return TextSpan(style: baseStyle, text: '');

    final children = <InlineSpan>[];
    final brokenSpans = CodexMarkup.findBrokenTagSpans(raw);
    final brokenStarts = {for (final s in brokenSpans) s.start: s};
    var cursor = 0;

    TextStyle brokenStyle() => baseStyle.copyWith(
      color: p.danger,
      fontWeight: FontWeight.w700,
      decoration: TextDecoration.underline,
      decorationColor: p.danger,
    );

    for (final m in _tagOrLinkPattern.allMatches(raw)) {
      if (m.start > cursor) {
        children.add(TextSpan(text: raw.substring(cursor, m.start)));
      }
      final full = m.group(0)!;
      final linkInner = m.group(1);
      if (linkInner != null && full.toLowerCase().startsWith('[link=')) {
        final closeStart = full.length - '[/link]'.length;
        final openEnd = full.indexOf(']') + 1;
        final openBroken = brokenStarts.containsKey(m.start);
        final closeBroken = brokenStarts.containsKey(m.start + closeStart);
        children.add(
          TextSpan(
            text: full.substring(0, openEnd),
            style: openBroken
                ? brokenStyle()
                : baseStyle.copyWith(color: p.textMuted),
          ),
        );
        children.add(
          TextSpan(
            text: linkInner,
            style: baseStyle.copyWith(
              color: p.accent,
              decoration: TextDecoration.underline,
              decorationColor: p.accent.withValues(alpha: 0.7),
            ),
          ),
        );
        children.add(
          TextSpan(
            text: full.substring(closeStart),
            style: closeBroken
                ? brokenStyle()
                : baseStyle.copyWith(color: p.textMuted),
          ),
        );
      } else {
        final isBroken = brokenStarts.containsKey(m.start);
        children.add(
          TextSpan(
            text: full,
            style: isBroken
                ? brokenStyle()
                : baseStyle.copyWith(color: p.textMuted),
          ),
        );
      }
      cursor = m.end;
    }

    if (cursor < raw.length) {
      children.add(TextSpan(text: raw.substring(cursor)));
    }

    return TextSpan(style: baseStyle, children: children);
  }

  void wrapSelection({
    required String openTag,
    required String closeTag,
    String placeholder = 'text',
  }) {
    value = CodexMarkup.applyTagToSelection(
      value,
      openTag: openTag,
      closeTag: closeTag,
      placeholder: placeholder,
    );
  }

  void applyExclusiveTag({
    required String tagName,
    String? tagValue,
    String placeholder = 'text',
  }) {
    value = CodexMarkup.applySingleOrReplaceTag(
      value,
      tagName: tagName,
      tagValue: tagValue,
      placeholder: placeholder,
    );
  }

  void applyCompositeFormatting({
    required String replacementText,
    CodexFontFamily? font,
    CodexTextScale? size,
    Color? color,
    Set<CodexTextEffect> effects = const {},
    CodexLogLink? link,
    String placeholder = 'text',
  }) {
    value = CodexMarkup.applyCompositeFormatting(
      value,
      replacementText: replacementText,
      font: font,
      size: size,
      color: color,
      effects: effects,
      link: link,
      placeholder: placeholder,
    );
  }
}
