import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import '../../models/lore_entry.dart';

enum CodexFontFamily {
  garamond('garamond', 'Garamond'),
  cinzel('cinzel', 'Cinzel'),
  figtree('figtree', 'Figtree'),
  mono('mono', 'Mono'),
  script('script', 'Script');

  const CodexFontFamily(this.tagValue, this.label);

  final String tagValue;
  final String label;

  static CodexFontFamily? fromTag(String raw) {
    final key = raw.trim().toLowerCase();
    for (final f in values) {
      if (f.tagValue == key) return f;
    }
    return null;
  }

  TextStyle toTextStyle(Color color, {required double fontSize}) =>
      switch (this) {
        CodexFontFamily.garamond => GoogleFonts.cormorantGaramond(
          fontSize: fontSize,
          fontWeight: FontWeight.w400,
          height: 1.55,
          color: color,
        ),
        CodexFontFamily.cinzel => GoogleFonts.cinzel(
          fontSize: fontSize * 0.90,
          fontWeight: FontWeight.w600,
          height: 1.50,
          letterSpacing: 0.6,
          color: color,
        ),
        CodexFontFamily.figtree => GoogleFonts.figtree(
          fontSize: fontSize * 0.86,
          fontWeight: FontWeight.w400,
          height: 1.52,
          color: color,
        ),
        CodexFontFamily.mono => GoogleFonts.jetBrainsMono(
          fontSize: fontSize * 0.80,
          fontWeight: FontWeight.w400,
          height: 1.52,
          color: color,
        ),
        CodexFontFamily.script => GoogleFonts.caveat(
          fontSize: fontSize * 1.15,
          fontWeight: FontWeight.w500,
          height: 1.42,
          color: color,
        ),
      };
}

enum CodexTextScale {
  sm('sm', 'Small', 0.82),
  md('md', 'Normal', 1.00),
  lg('lg', 'Large', 1.24),
  xl('xl', 'Display', 1.52);

  const CodexTextScale(this.tagValue, this.label, this.factor);

  final String tagValue;
  final String label;
  final double factor;

  static CodexTextScale? fromTag(String raw) {
    final key = raw.trim().toLowerCase();
    for (final s in values) {
      if (s.tagValue == key) return s;
    }
    return null;
  }
}

enum CodexTextEffect {
  // Static typographic & ink effects
  bold('bold', 'Bold Ink', isStatic: true),
  underline('underline', 'Underscored', isStatic: true),
  crossed('crossed', 'Ink-Struck', isStatic: true),
  highlight('highlight', 'Gilded Highlight', isStatic: true),
  shadow('shadow', 'Carved Shadow', isStatic: true),
  spaced('spaced', 'Wide Spacing', isStatic: true),
  smudge('smudge', 'Ink Smudge', isStatic: true),
  whisper('whisper', 'Whisper', isStatic: true),
  crimson('crimson', 'Crimson Stain', isStatic: true),

  // Dynamic & interactive effects
  glow('glow', 'Arcane Glow', isStatic: false),
  shake('shake', 'Tremor', isStatic: false),
  glitch('glitch', 'Glitch', isStatic: false),
  drift('drift', 'Ethereal Drift', isStatic: false),
  wave('wave', 'Ripple Wave', isStatic: false),
  pulse('pulse', 'Arcane Pulse', isStatic: false),
  flicker('flicker', 'Candle Flicker', isStatic: false),
  breathe('breathe', 'Dread Throb', isStatic: false),
  prismatic('prismatic', 'Prismatic Veil', isStatic: false),

  // Cipher & redaction effects
  scramble('scramble', 'Jumbled', isStatic: false),
  runic('runic', 'Runic Cipher', isStatic: false),
  caesar('caesar', 'Shift Cipher', isStatic: false),
  morse('morse', 'Signal Cipher', isStatic: false),
  redacted('redacted', 'Redacted', isStatic: false),

  // Clearance-gated classified redaction effects (Level 5+ reveal only)
  expunged('expunged', 'Data Expunged', isStatic: false, minRevealLevel: 5),
  corrupted('corrupted', 'Data Corrupted', isStatic: false, minRevealLevel: 5);

  const CodexTextEffect(
    this.tagValue,
    this.label, {
    required this.isStatic,
    this.minRevealLevel,
  });

  final String tagValue;
  final String label;
  final bool isStatic;
  final int? minRevealLevel;

  bool get isClassified => minRevealLevel != null;

  static CodexTextEffect? fromTag(String raw) {
    final key = raw.trim().toLowerCase();
    for (final e in values) {
      if (e.tagValue == key) return e;
    }
    return null;
  }

  static Set<CodexTextEffect>? parseList(String raw) {
    final parts = raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);
    final result = <CodexTextEffect>{};
    for (final part in parts) {
      final parsed = fromTag(part);
      if (parsed == null) return null;
      result.add(parsed);
    }
    return result.isEmpty ? null : result;
  }
}

@immutable
class CodexLogLink {
  const CodexLogLink({required this.division, required this.entryId});

  final ArchiveDivision division;
  final String entryId;

  String get divisionKey => division.firestoreCollection ?? 'artifacts';

  String get tagValue => '$divisionKey:$entryId';

  static CodexLogLink? tryParse(String raw) {
    final idx = raw.indexOf(':');
    if (idx <= 0 || idx >= raw.length - 1) return null;
    final divRaw = raw.substring(0, idx).trim().toLowerCase();
    final id = raw.substring(idx + 1).trim();
    if (id.isEmpty) return null;

    final division = switch (divRaw) {
      'artifacts' || 'artifact' => ArchiveDivision.artifacts,
      'realms' || 'realm' => ArchiveDivision.realms,
      'groups_of_interest' || 'group_of_interest' || 'goi' =>
        ArchiveDivision.groupsOfInterest,
      'entities' || 'entity' => ArchiveDivision.entities,
      _ => null,
    };
    if (division == null) return null;
    return CodexLogLink(division: division, entryId: id);
  }

  @override
  bool operator ==(Object other) =>
      other is CodexLogLink &&
      other.division == division &&
      other.entryId == entryId;

  @override
  int get hashCode => Object.hash(division, entryId);
}

@immutable
class CodexStyledSegment {
  const CodexStyledSegment({
    required this.text,
    this.font,
    this.scale,
    this.color,
    this.effects = const {},
    this.link,
  });

  final String text;
  final CodexFontFamily? font;
  final CodexTextScale? scale;
  final Color? color;
  final Set<CodexTextEffect> effects;
  final CodexLogLink? link;
}

enum _TagKind { font, size, color, fx, link }

class _OpenTag {
  const _OpenTag({
    required this.kind,
    this.font,
    this.scale,
    this.color,
    this.effects = const {},
    this.link,
  });

  final _TagKind kind;
  final CodexFontFamily? font;
  final CodexTextScale? scale;
  final Color? color;
  final Set<CodexTextEffect> effects;
  final CodexLogLink? link;
}

abstract final class CodexMarkup {
  static const namedColors = <({String name, Color color})>[
    (name: 'Gold', color: Color(0xFFD2A94C)),
    (name: 'Violet', color: Color(0xFFA679CF)),
    (name: 'Crimson', color: Color(0xFFD0604A)),
    (name: 'Sage', color: Color(0xFF6FAE7A)),
    (name: 'Azure', color: Color(0xFF7FA3C7)),
    (name: 'Amber', color: Color(0xFFE89B3C)),
    (name: 'Rose', color: Color(0xFFE285B5)),
    (name: 'Cyan', color: Color(0xFF5CC8D7)),
    (name: 'Ivory', color: Color(0xFFEFE4CC)),
    (name: 'Charcoal', color: Color(0xFF2B2114)),
  ];

  static Color? tryParseColor(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    for (final entry in namedColors) {
      if (entry.name.toLowerCase() == trimmed.toLowerCase()) {
        return entry.color;
      }
    }
    final hex = trimmed.startsWith('#') ? trimmed.substring(1) : trimmed;
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
    final rgb = int.parse(hex, radix: 16);
    return Color(0xFF000000 | rgb);
  }

  static String formatColorHex(Color color) {
    final r = (color.r * 255).round().clamp(0, 255);
    final g = (color.g * 255).round().clamp(0, 255);
    final b = (color.b * 255).round().clamp(0, 255);
    String two(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '#${two(r)}${two(g)}${two(b)}';
  }

  static final _tagPattern = RegExp(
    r'\[(/?)(font|size|color|fx|link)(?:=([^\]]+))?\]',
    caseSensitive: false,
  );

  static final _trailingOpenTag = RegExp(
    r'\[(font|size|color|fx|link)=([^\]]+)\]$',
  );
  static final _leadingCloseTag = RegExp(r'^\[/(font|size|color|fx|link)\]');

  static List<CodexStyledSegment> parse(
    String input, {
    bool dropOrphanClosers = false,
  }) {
    if (input.isEmpty) return const [];

    final segments = <CodexStyledSegment>[];
    final stack = <_OpenTag>[];
    final unmatchedOpenKinds = <_TagKind>[];
    var cursor = 0;

    void emitText(String text) {
      if (text.isEmpty) return;
      CodexFontFamily? font;
      CodexTextScale? scale;
      Color? color;
      final effects = <CodexTextEffect>{};
      CodexLogLink? link;
      for (final tag in stack) {
        if (tag.font != null) font = tag.font;
        if (tag.scale != null) scale = tag.scale;
        if (tag.color != null) color = tag.color;
        if (tag.effects.isNotEmpty) effects.addAll(tag.effects);
        if (tag.link != null) link = tag.link;
      }
      segments.add(
        CodexStyledSegment(
          text: text,
          font: font,
          scale: scale,
          color: color,
          effects: Set.unmodifiable(effects),
          link: link,
        ),
      );
    }

    for (final match in _tagPattern.allMatches(input)) {
      final isClosing = match.group(1) == '/';
      final tagName = match.group(2)!.toLowerCase();
      final tagValue = match.group(3);

      final kind = switch (tagName) {
        'font' => _TagKind.font,
        'size' => _TagKind.size,
        'color' => _TagKind.color,
        'fx' => _TagKind.fx,
        'link' => _TagKind.link,
        _ => null,
      };
      if (kind == null) continue;

      if (isClosing) {
        if (tagValue != null) continue;
        final closeIdx = stack.lastIndexWhere((t) => t.kind == kind);
        if (closeIdx == -1) {
          final unknownIdx = unmatchedOpenKinds.lastIndexOf(kind);
          if (unknownIdx != -1) {
            unmatchedOpenKinds.removeAt(unknownIdx);
            continue;
          }
          if (dropOrphanClosers) {
            emitText(input.substring(cursor, match.start));
            cursor = match.end;
          }
          continue;
        }
        emitText(input.substring(cursor, match.start));
        stack.removeAt(closeIdx);
        cursor = match.end;
      } else {
        if (tagValue == null) continue;
        final openTag = _parseOpenTag(kind, tagValue);
        if (openTag == null) {
          unmatchedOpenKinds.add(kind);
          continue;
        }
        emitText(input.substring(cursor, match.start));
        stack.add(openTag);
        cursor = match.end;
      }
    }

    if (cursor < input.length) {
      emitText(input.substring(cursor));
    }

    return segments;
  }

  /// Identifies broken/unmatched markup tag character ranges inside [input].
  static List<({int start, int end, bool isClosing, String tagName})>
  findBrokenTagSpans(String input) {
    if (input.isEmpty) return const [];
    final openStack = <({int start, int end, _TagKind kind, String tagName})>[];
    final broken = <({int start, int end, bool isClosing, String tagName})>[];

    for (final m in _tagPattern.allMatches(input)) {
      final isClosing = m.group(1) == '/';
      final tagName = m.group(2)!.toLowerCase();
      final tagValue = m.group(3);
      final kind = switch (tagName) {
        'font' => _TagKind.font,
        'size' => _TagKind.size,
        'color' => _TagKind.color,
        'fx' => _TagKind.fx,
        'link' => _TagKind.link,
        _ => null,
      };
      if (kind == null) continue;

      if (isClosing) {
        if (tagValue != null) continue;
        final idx = openStack.lastIndexWhere((e) => e.kind == kind);
        if (idx == -1) {
          broken.add((
            start: m.start,
            end: m.end,
            isClosing: true,
            tagName: tagName,
          ));
        } else {
          openStack.removeAt(idx);
        }
      } else {
        if (tagValue == null || _parseOpenTag(kind, tagValue) == null) {
          broken.add((
            start: m.start,
            end: m.end,
            isClosing: false,
            tagName: tagName,
          ));
          continue;
        }
        openStack.add((
          start: m.start,
          end: m.end,
          kind: kind,
          tagName: tagName,
        ));
      }
    }

    for (final unclosed in openStack) {
      broken.add((
        start: unclosed.start,
        end: unclosed.end,
        isClosing: false,
        tagName: unclosed.tagName,
      ));
    }
    broken.sort((a, b) => a.start.compareTo(b.start));
    return broken;
  }

  static bool hasBrokenTags(String input) => findBrokenTagSpans(input).isNotEmpty;

  /// Removes orphan closing tags, closes trailing unclosed tags (or drops them
  /// if they wrap no content), and strips empty `[tag=...]...[/tag]` wrappers.
  static String repairBrokenTags(String input) {
    if (input.isEmpty) return input;

    // 1. Strip orphan closers first.
    final openStack = <({int start, int end, _TagKind kind, String tagName})>[];
    final dropRanges = <({int start, int end})>[];

    for (final m in _tagPattern.allMatches(input)) {
      final isClosing = m.group(1) == '/';
      final tagName = m.group(2)!.toLowerCase();
      final tagValue = m.group(3);
      final kind = switch (tagName) {
        'font' => _TagKind.font,
        'size' => _TagKind.size,
        'color' => _TagKind.color,
        'fx' => _TagKind.fx,
        'link' => _TagKind.link,
        _ => null,
      };
      if (kind == null) continue;

      if (isClosing) {
        if (tagValue != null) continue;
        final idx = openStack.lastIndexWhere((e) => e.kind == kind);
        if (idx == -1) {
          dropRanges.add((start: m.start, end: m.end));
        } else {
          openStack.removeAt(idx);
        }
      } else {
        if (tagValue == null || _parseOpenTag(kind, tagValue) == null) continue;
        openStack.add((
          start: m.start,
          end: m.end,
          kind: kind,
          tagName: tagName,
        ));
      }
    }

    var current = _removeSortedRanges(input, dropRanges);

    // 2. Iteratively remove empty `[tag=...][/tag]` shells while preserving any
    // whitespace/newlines inside them.
    final emptyTagPattern = RegExp(
      r'\[(font|size|color|fx|link)=[^\]]+\](\s*)\[/\1\]',
      caseSensitive: false,
    );
    while (true) {
      final next = current.replaceAllMapped(
        emptyTagPattern,
        (m) => m.group(2) ?? '',
      );
      if (next == current) break;
      current = next;
    }

    // 3. Handle any remaining unclosed openers at EOF: drop if trailing whitespace
    // only, or append matching closing tags so the text stays balanced.
    final remaining = findBrokenTagSpans(
      current,
    ).where((s) => !s.isClosing).toList();
    if (remaining.isNotEmpty) {
      final afterLastOpen = current.substring(remaining.last.end).trim();
      if (afterLastOpen.isEmpty) {
        current = _removeSortedRanges(
          current,
          [for (final r in remaining) (start: r.start, end: r.end)],
        );
      } else {
        final buf = StringBuffer(current);
        for (final r in remaining.reversed) {
          buf.write('[/${r.tagName}]');
        }
        current = buf.toString();
      }
    }

    return current;
  }

  static String _removeSortedRanges(
    String input,
    List<({int start, int end})> ranges,
  ) {
    if (ranges.isEmpty) return input;
    final sorted = List<({int start, int end})>.of(ranges)
      ..sort((a, b) => a.start.compareTo(b.start));
    final buf = StringBuffer();
    var cursor = 0;
    for (final r in sorted) {
      if (r.start > cursor) {
        buf.write(input.substring(cursor, r.start));
      }
      if (r.end > cursor) cursor = r.end;
    }
    if (cursor < input.length) {
      buf.write(input.substring(cursor));
    }
    return buf.toString();
  }

  static _OpenTag? _parseOpenTag(_TagKind kind, String rawValue) =>
      switch (kind) {
        _TagKind.font => () {
          final font = CodexFontFamily.fromTag(rawValue);
          return font == null ? null : _OpenTag(kind: kind, font: font);
        }(),
        _TagKind.size => () {
          final scale = CodexTextScale.fromTag(rawValue);
          return scale == null ? null : _OpenTag(kind: kind, scale: scale);
        }(),
        _TagKind.color => () {
          final color = tryParseColor(rawValue);
          return color == null ? null : _OpenTag(kind: kind, color: color);
        }(),
        _TagKind.fx => () {
          final parsed = CodexTextEffect.parseList(rawValue);
          return parsed == null ? null : _OpenTag(kind: kind, effects: parsed);
        }(),
        _TagKind.link => () {
          final link = CodexLogLink.tryParse(rawValue);
          return link == null ? null : _OpenTag(kind: kind, link: link);
        }(),
      };

  static String stripTags(String input, {bool maskClassified = false}) {
    final buffer = StringBuffer();
    for (final seg in parse(input)) {
      if (maskClassified && seg.effects.contains(CodexTextEffect.expunged)) {
        buffer.write('[DATA EXPUNGED]');
      } else if (maskClassified &&
          seg.effects.contains(CodexTextEffect.corrupted)) {
        buffer.write('[DATA CORRUPTED]');
      } else {
        buffer.write(seg.text);
      }
    }
    return buffer.toString();
  }

  /// Finds any immediately enclosing `[tagName=value]...[/tagName]` pair around
  /// the current selection (even when interleaved with other adjacent tags).
  static ({int openStart, int openEnd, int closeStart, int closeEnd, String value})?
  findEnclosingTag(TextEditingValue value, String tagName) {
    final text = value.text;
    final sel = value.selection;
    if (!sel.isValid || sel.start < 0 || sel.end > text.length) return null;

    final target = tagName.toLowerCase();
    var scanLeft = sel.start;
    var scanRight = sel.end;

    // Include adjacent enclosing tags if the user selected inside them.
    ({int openStart, int openEnd, String value})? foundOpen;
    while (scanLeft > 0) {
      final m = _trailingOpenTag.firstMatch(text.substring(0, scanLeft));
      if (m == null) break;
      final name = m.group(1)!.toLowerCase();
      if (name == target) {
        foundOpen = (
          openStart: m.start,
          openEnd: m.end,
          value: m.group(2)!,
        );
        break;
      }
      scanLeft = m.start;
    }
    if (foundOpen == null) return null;

    ({int closeStart, int closeEnd})? foundClose;
    while (scanRight < text.length) {
      final m = _leadingCloseTag.firstMatch(text.substring(scanRight));
      if (m == null) break;
      final name = m.group(1)!.toLowerCase();
      if (name == target) {
        foundClose = (
          closeStart: scanRight + m.start,
          closeEnd: scanRight + m.end,
        );
        break;
      }
      scanRight += m.end;
    }
    if (foundClose == null) return null;

    return (
      openStart: foundOpen.openStart,
      openEnd: foundOpen.openEnd,
      closeStart: foundClose.closeStart,
      closeEnd: foundClose.closeEnd,
      value: foundOpen.value,
    );
  }

  /// Inspects any enclosing `[fx=...]` tags around the current selection so the
  /// UI can pre-select active effects.
  static Set<CodexTextEffect> activeEffectsAtSelection(TextEditingValue value) {
    final enclosing = findEnclosingTag(value, 'fx');
    if (enclosing == null) return const {};
    return CodexTextEffect.parseList(enclosing.value) ?? const {};
  }

  /// Applies `[tagName=tagValue]...[/tagName]` cleanly:
  /// - If an enclosing `[tagName=...]` already wraps the selection, replaces its
  ///   value in-place (or removes it when [tagValue] is null) so two tags of
  ///   the same kind (e.g. two fonts or two sizes) never stack.
  /// - Also strips redundant inner `[tagName=...]`/`[/tagName]` tags inside the
  ///   selection before wrapping.
  static TextEditingValue applySingleOrReplaceTag(
    TextEditingValue value, {
    required String tagName,
    String? tagValue,
    String placeholder = 'text',
  }) {
    final normalizedName = tagName.toLowerCase();
    final enclosing = findEnclosingTag(value, normalizedName);

    if (enclosing != null) {
      final text = value.text;
      final sel = value.selection;
      if (tagValue == null) {
        final withoutClose = text.replaceRange(
          enclosing.closeStart,
          enclosing.closeEnd,
          '',
        );
        final nextText = withoutClose.replaceRange(
          enclosing.openStart,
          enclosing.openEnd,
          '',
        );
        final delta = enclosing.openEnd - enclosing.openStart;
        return value.copyWith(
          text: nextText,
          selection: TextSelection(
            baseOffset: (sel.start - delta).clamp(0, nextText.length),
            extentOffset: (sel.end - delta).clamp(0, nextText.length),
          ),
          composing: TextRange.empty,
        );
      }

      final newOpen = '[$normalizedName=$tagValue]';
      final nextText = text.replaceRange(
        enclosing.openStart,
        enclosing.openEnd,
        newOpen,
      );
      final delta =
          newOpen.length - (enclosing.openEnd - enclosing.openStart);
      return value.copyWith(
        text: nextText,
        selection: TextSelection(
          baseOffset: (sel.start + delta).clamp(0, nextText.length),
          extentOffset: (sel.end + delta).clamp(0, nextText.length),
        ),
        composing: TextRange.empty,
      );
    }

    if (tagValue == null) {
      return _stripKindInsideSelection(value, normalizedName);
    }

    final cleaned = _stripKindInsideSelection(value, normalizedName);
    return applyTagToSelection(
      cleaned,
      openTag: '[$normalizedName=$tagValue]',
      closeTag: '[/$normalizedName]',
      placeholder: placeholder,
    );
  }

  /// Counts plain-text occurrences of [target] inside [value]'s active
  /// selection (or the entire document when collapsed) while skipping `[...]`
  /// markup tags and segments already tagged with `expunged` or `corrupted`.
  static int countAutoMaskMatches(
    TextEditingValue value, {
    required String target,
    bool caseSensitive = false,
  }) => _findAutoMaskRanges(
    value,
    target: target,
    caseSensitive: caseSensitive,
  ).length;

  /// Automatically wraps every plain-text occurrence of specific letters or
  /// substrings matching [target] with `[fx=<effect>]...[/fx]` inside the active
  /// selection (or entire document when selection is collapsed).
  static TextEditingValue wrapOccurrences(
    TextEditingValue value, {
    required String target,
    CodexTextEffect effect = CodexTextEffect.expunged,
    bool caseSensitive = false,
  }) {
    final ranges = _findAutoMaskRanges(
      value,
      target: target,
      caseSensitive: caseSensitive,
    );
    if (ranges.isEmpty) return value;

    final open = '[fx=${effect.tagValue}]';
    const close = '[/fx]';
    final text = value.text;
    final buf = StringBuffer();
    var cursor = 0;
    for (final r in ranges) {
      buf.write(text.substring(cursor, r.start));
      buf.write(open);
      buf.write(text.substring(r.start, r.end));
      buf.write(close);
      cursor = r.end;
    }
    buf.write(text.substring(cursor));
    final nextText = buf.toString();
    final added = ranges.length * (open.length + close.length);

    final sel = value.selection;
    final nextSel = sel.isValid && !sel.isCollapsed
        ? TextSelection(
            baseOffset: sel.start.clamp(0, nextText.length),
            extentOffset: (sel.end + added).clamp(0, nextText.length),
          )
        : TextSelection.collapsed(
            offset: (ranges.last.end + added).clamp(0, nextText.length),
          );
    return value.copyWith(
      text: nextText,
      selection: nextSel,
      composing: TextRange.empty,
    );
  }

  static List<({int start, int end})> _findAutoMaskRanges(
    TextEditingValue value, {
    required String target,
    bool caseSensitive = false,
  }) {
    if (target.isEmpty) return const [];
    final text = value.text;
    final sel = value.selection;
    final hasSel =
        sel.isValid && sel.start >= 0 && sel.end <= text.length && !sel.isCollapsed;
    final rangeStart = hasSel ? sel.start : 0;
    final rangeEnd = hasSel ? sel.end : text.length;

    final needle = caseSensitive ? target : target.toLowerCase();
    final matches = <({int start, int end})>[];
    final fxStack = <Set<CodexTextEffect>>[];

    var i = 0;
    while (i < rangeEnd) {
      if (text.codeUnitAt(i) == 0x5B /* '[' */) {
        final closeBracket = text.indexOf(']', i + 1);
        if (closeBracket != -1) {
          final rawTag = text.substring(i + 1, closeBracket).trim();
          final lower = rawTag.toLowerCase();
          if (lower == '/fx' && fxStack.isNotEmpty) {
            fxStack.removeLast();
          } else if (lower.startsWith('fx=')) {
            final parsed =
                CodexTextEffect.parseList(rawTag.substring(3)) ?? const {};
            fxStack.add(parsed);
          }
          i = closeBracket + 1;
          continue;
        }
      }

      final alreadyClassified = fxStack.any(
        (s) =>
            s.contains(CodexTextEffect.expunged) ||
            s.contains(CodexTextEffect.corrupted),
      );
      if (i >= rangeStart &&
          !alreadyClassified &&
          i + target.length <= rangeEnd) {
        final slice = text.substring(i, i + target.length);
        final cmp = caseSensitive ? slice : slice.toLowerCase();
        if (cmp == needle && !slice.contains('[') && !slice.contains(']')) {
          matches.add((start: i, end: i + target.length));
          i += target.length;
          continue;
        }
      }
      i++;
    }
    return matches;
  }

  /// Inspects active formatting tags wrapping or contained inside [value]'s
  /// current selection, along with the tag-stripped selected plain text.
  static ({
    CodexFontFamily? font,
    CodexTextScale? size,
    Color? color,
    Set<CodexTextEffect> effects,
    CodexLogLink? link,
    String selectedPlainText,
  })
  inspectSelectionStyles(TextEditingValue value) {
    final text = value.text;
    final sel = value.selection;
    final hasValid =
        sel.isValid && sel.start >= 0 && sel.end <= text.length && sel.start < sel.end;
    final rawSelected = hasValid ? text.substring(sel.start, sel.end) : '';
    final plain = stripTags(rawSelected);

    final enclosingFont = findEnclosingTag(value, 'font');
    final enclosingSize = findEnclosingTag(value, 'size');
    final enclosingColor = findEnclosingTag(value, 'color');
    final enclosingFx = findEnclosingTag(value, 'fx');
    final enclosingLink = findEnclosingTag(value, 'link');

    var font =
        enclosingFont == null ? null : CodexFontFamily.fromTag(enclosingFont.value);
    var size =
        enclosingSize == null ? null : CodexTextScale.fromTag(enclosingSize.value);
    var color = enclosingColor == null ? null : tryParseColor(enclosingColor.value);
    var effects = enclosingFx == null
        ? <CodexTextEffect>{}
        : (CodexTextEffect.parseList(enclosingFx.value) ?? <CodexTextEffect>{});
    var link =
        enclosingLink == null ? null : CodexLogLink.tryParse(enclosingLink.value);

    if (rawSelected.isNotEmpty) {
      final segs = parse(rawSelected);
      for (final seg in segs) {
        if (seg.text.isEmpty) continue;
        font ??= seg.font;
        size ??= seg.scale;
        color ??= seg.color;
        if (effects.isEmpty && seg.effects.isNotEmpty) {
          effects = Set<CodexTextEffect>.of(seg.effects);
        }
        link ??= seg.link;
        break;
      }
    }

    return (
      font: font,
      size: size,
      color: color,
      effects: effects,
      link: link,
      selectedPlainText: plain,
    );
  }

  /// Replaces the selected range (and any enclosing style tags of the five
  /// supported kinds) with [replacementText] wrapped in the chosen [font],
  /// [size], [color], [effects], and [link] tags in one operation.
  static TextEditingValue applyCompositeFormatting(
    TextEditingValue value, {
    required String replacementText,
    CodexFontFamily? font,
    CodexTextScale? size,
    Color? color,
    Set<CodexTextEffect> effects = const {},
    CodexLogLink? link,
    String placeholder = 'text',
  }) {
    var current = value;
    if (!current.selection.isValid ||
        current.selection.start < 0 ||
        current.selection.end > current.text.length) {
      final end = current.text.length;
      current = current.copyWith(
        selection: TextSelection.collapsed(offset: end),
        composing: TextRange.empty,
      );
    }

    const kinds = ['fx', 'color', 'size', 'font', 'link'];
    for (final kind in kinds) {
      while (findEnclosingTag(current, kind) != null) {
        current = applySingleOrReplaceTag(current, tagName: kind, tagValue: null);
      }
      current = _stripKindInsideSelection(current, kind);
    }

    final text = current.text;
    final sel = current.selection;
    final start = sel.start.clamp(0, text.length);
    final end = sel.end.clamp(0, text.length);
    final inner = replacementText.isEmpty ? placeholder : replacementText;

    final openPrefix = StringBuffer();
    final closeSuffix = StringBuffer();
    final closers = <String>[];

    if (link != null) {
      openPrefix.write('[link=${link.division.firestoreCollection ?? 'artifacts'}:${link.entryId}]');
      closers.add('[/link]');
    }
    if (font != null) {
      openPrefix.write('[font=${font.tagValue}]');
      closers.add('[/font]');
    }
    if (size != null) {
      openPrefix.write('[size=${size.tagValue}]');
      closers.add('[/size]');
    }
    if (color != null) {
      openPrefix.write('[color=${formatColorHex(color)}]');
      closers.add('[/color]');
    }
    if (effects.isNotEmpty) {
      final ordered = CodexTextEffect.values
          .where(effects.contains)
          .map((e) => e.tagValue)
          .join(',');
      if (ordered.isNotEmpty) {
        openPrefix.write('[fx=$ordered]');
        closers.add('[/fx]');
      }
    }

    for (final close in closers.reversed) {
      closeSuffix.write(close);
    }

    final open = openPrefix.toString();
    final replacement = '$open$inner$closeSuffix';
    final nextText = text.replaceRange(start, end, replacement);
    final innerStart = start + open.length;
    final innerEnd = innerStart + inner.length;

    return current.copyWith(
      text: nextText,
      selection: TextSelection(baseOffset: innerStart, extentOffset: innerEnd),
      composing: TextRange.empty,
    );
  }

  static TextEditingValue _stripKindInsideSelection(
    TextEditingValue value,
    String tagName,
  ) {
    final sel = value.selection;
    if (!sel.isValid || sel.isCollapsed) return value;
    final text = value.text;
    var start = sel.start.clamp(0, text.length);
    var end = sel.end.clamp(0, text.length);
    if (start >= end) return value;

    final kindPattern = RegExp(
      '\\[(/?)$tagName(?:=[^\\]]+)?\\]',
      caseSensitive: false,
    );

    // Expand boundaries outward if a non-collapsed selection splits an
    // individual `[tag]` / `[/tag]` token in half.
    for (final m in kindPattern.allMatches(text)) {
      if (m.start < start && m.end > start) {
        start = m.start;
      }
      if (m.start < end && m.end > end) {
        end = m.end;
      }
    }

    final activeBeforeStart = <({int start, int end, String raw})>[];
    final openStackInside = <String>[];
    var needCloseBeforeStart = 0;

    for (final m in kindPattern.allMatches(text)) {
      final isClosing = m.group(1) == '/';
      final raw = m.group(0)!;
      if (m.end <= start) {
        if (isClosing) {
          if (activeBeforeStart.isNotEmpty) activeBeforeStart.removeLast();
        } else {
          activeBeforeStart.add((start: m.start, end: m.end, raw: raw));
        }
      } else if (m.start >= start && m.end <= end) {
        if (isClosing) {
          if (openStackInside.isNotEmpty) {
            openStackInside.removeLast();
          } else if (activeBeforeStart.isNotEmpty) {
            activeBeforeStart.removeLast();
            needCloseBeforeStart++;
          }
        } else {
          openStackInside.add(raw);
        }
      }
    }

    final inner = text.substring(start, end);
    final strippedInner = inner.replaceAll(kindPattern, '');
    if (strippedInner == inner &&
        needCloseBeforeStart == 0 &&
        openStackInside.isEmpty) {
      return value;
    }

    final closePrefix = '[/$tagName]' * needCloseBeforeStart;
    final reopenSuffix = openStackInside.join();

    final before = text.substring(0, start);
    var after = text.substring(end);
    // Drop redundant immediate closer after selection if reopened span is empty.
    var resolvedSuffix = reopenSuffix;
    if (resolvedSuffix.isNotEmpty) {
      final closeTag = '[/$tagName]';
      while (resolvedSuffix.isNotEmpty &&
          after.toLowerCase().startsWith(closeTag)) {
        final lastOpenIdx = resolvedSuffix.lastIndexOf('[');
        if (lastOpenIdx == -1) break;
        resolvedSuffix = resolvedSuffix.substring(0, lastOpenIdx);
        after = after.substring(closeTag.length);
      }
    }

    final nextText = '$before$closePrefix$strippedInner$resolvedSuffix$after';
    final selStart = start + closePrefix.length;
    return value.copyWith(
      text: nextText,
      selection: TextSelection(
        baseOffset: selStart,
        extentOffset: selStart + strippedInner.length,
      ),
      composing: TextRange.empty,
    );
  }

  /// Wraps the current selection in [value] with [openTag] / [closeTag], or
  /// inserts [placeholder] wrapped in the tags at a collapsed cursor.
  static TextEditingValue applyTagToSelection(
    TextEditingValue value, {
    required String openTag,
    required String closeTag,
    String placeholder = 'text',
  }) {
    final text = value.text;
    final sel = value.selection;
    final hasValidSel = sel.isValid && sel.start >= 0 && sel.end <= text.length;
    final start = hasValidSel ? sel.start : text.length;
    final end = hasValidSel ? sel.end : text.length;

    final inner = start < end ? text.substring(start, end) : placeholder;
    final replacement = '$openTag$inner$closeTag';
    final nextText = text.replaceRange(start, end, replacement);

    final innerStart = start + openTag.length;
    final innerEnd = innerStart + inner.length;
    return value.copyWith(
      text: nextText,
      selection: TextSelection(baseOffset: innerStart, extentOffset: innerEnd),
      composing: TextRange.empty,
    );
  }

  /// Splits [content] into non-empty text blocks while preserving exact leading,
  /// intermediate, and trailing blank lines as well as per-line indentation.
  static ({
    int leadingBlankLines,
    List<({String text, int blankLinesAfter})> blocks,
    int trailingBlankLines,
  })
  splitParagraphLayout(String content) {
    final normalized = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    if (normalized.isEmpty) {
      return (leadingBlankLines: 0, blocks: const [], trailingBlankLines: 0);
    }

    final lines = normalized.split('\n');
    final blocks = <String>[];
    final gaps = <int>[];
    final currentLines = <String>[];
    var leadingBlankLines = 0;
    var pendingBlankLines = 0;

    for (final line in lines) {
      if (line.trim().isEmpty) {
        if (currentLines.isNotEmpty) {
          blocks.add(currentLines.join('\n'));
          currentLines.clear();
          pendingBlankLines = 1;
        } else if (blocks.isEmpty) {
          leadingBlankLines++;
        } else {
          pendingBlankLines++;
        }
      } else {
        if (blocks.isNotEmpty && currentLines.isEmpty) {
          gaps.add(pendingBlankLines);
          pendingBlankLines = 0;
        }
        currentLines.add(line);
      }
    }

    if (currentLines.isNotEmpty) {
      blocks.add(currentLines.join('\n'));
    }

    final resolvedBlocks = [
      for (var i = 0; i < blocks.length; i++)
        (
          text: blocks[i],
          blankLinesAfter: i < gaps.length ? gaps[i] : 0,
        ),
    ];

    return (
      leadingBlankLines: blocks.isEmpty ? 0 : leadingBlankLines,
      blocks: resolvedBlocks,
      trailingBlankLines: blocks.isEmpty ? 0 : pendingBlankLines,
    );
  }

  /// Splits [content] into non-empty text blocks while counting the exact
  /// number of blank lines between consecutive blocks and preserving
  /// leading indentation on every line.
  static List<({String text, int blankLinesAfter})> splitParagraphsWithSpacing(
    String content,
  ) => splitParagraphLayout(content).blocks;
}

abstract final class CodexCipher {
  static const _jumbledAlphabet = 'ᚠᚢᚦᚨᚱᚲᚷᚹᚺᚾᛁᛃᛇᛈᛉᛊᛏᛒᛖᛗ#%?&§∆ΨΩ';
  static const _corruptedAlphabet = '▓▒░∆§#@%!?*╬╫╪';
  static const _runeAlphabet = 'ᚠᚢᚦᚨᚱᚲᚷᚹᚺᚾᛁᛃᛇᛈᛉᛊᛏᛒᛖᛗᛚᛜᛞᛟ';
  static const _morseTable = <String, String>{
    'A': '·−',
    'B': '−···',
    'C': '−·−·',
    'D': '−··',
    'E': '·',
    'F': '··−·',
    'G': '−−·',
    'H': '····',
    'I': '··',
    'J': '·−−−',
    'K': '−·−',
    'L': '·−··',
    'M': '−−',
    'N': '−·',
    'O': '−−−',
    'P': '·−−·',
    'Q': '−−·−',
    'R': '·−·',
    'S': '···',
    'T': '−',
    'U': '··−',
    'V': '···−',
    'W': '·−−',
    'X': '−··−',
    'Y': '−·−−',
    'Z': '−−··',
    '0': '−−−−−',
    '1': '·−−−−',
    '2': '··−−−',
    '3': '···−−',
    '4': '····−',
    '5': '·····',
    '6': '−····',
    '7': '−−···',
    '8': '−−−··',
    '9': '−−−−·',
  };

  static String toExpunged(String source) {
    final buf = StringBuffer();
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      buf.write(ch.trim().isEmpty ? ch : '█');
    }
    return buf.toString();
  }

  static String toCorrupted(String source, int tick) {
    final buf = StringBuffer();
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (ch.trim().isEmpty) {
        buf.write(ch);
      } else {
        final idx =
            (i * 29 + tick * 19 + ch.codeUnitAt(0)) % _corruptedAlphabet.length;
        buf.write(_corruptedAlphabet[idx]);
      }
    }
    return buf.toString();
  }

  static String toJumbled(String source, int tick) {
    final buf = StringBuffer();
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (ch.trim().isEmpty) {
        buf.write(ch);
      } else {
        final idx =
            (i * 31 + tick * 17 + ch.codeUnitAt(0)) % _jumbledAlphabet.length;
        buf.write(_jumbledAlphabet[idx]);
      }
    }
    return buf.toString();
  }

  static String toRunes(String source) {
    final buf = StringBuffer();
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (ch.trim().isEmpty) {
        buf.write(ch);
      } else {
        final upper = ch.toUpperCase().codeUnitAt(0);
        final idx = (upper + i * 3) % _runeAlphabet.length;
        buf.write(_runeAlphabet[idx]);
      }
    }
    return buf.toString();
  }

  static String toCaesar(String source, int shift) {
    final normalizedShift = ((shift % 26) + 26) % 26;
    if (normalizedShift == 0) return source;
    final buf = StringBuffer();
    for (var i = 0; i < source.length; i++) {
      final code = source.codeUnitAt(i);
      if (code >= 65 && code <= 90) {
        buf.writeCharCode(65 + (code - 65 + normalizedShift) % 26);
      } else if (code >= 97 && code <= 122) {
        buf.writeCharCode(97 + (code - 97 + normalizedShift) % 26);
      } else {
        buf.writeCharCode(code);
      }
    }
    return buf.toString();
  }

  static String toMorse(String source) {
    final buf = StringBuffer();
    var needSpace = false;
    for (var i = 0; i < source.length; i++) {
      final ch = source[i];
      if (ch.trim().isEmpty) {
        if (buf.isNotEmpty) buf.write(' / ');
        needSpace = false;
        continue;
      }
      final code = _morseTable[ch.toUpperCase()];
      if (needSpace) buf.write(' ');
      buf.write(code ?? ch);
      needSpace = true;
    }
    return buf.toString();
  }
}
