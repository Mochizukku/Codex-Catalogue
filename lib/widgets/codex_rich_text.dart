import 'dart:math' as math;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../core/markup/codex_markup.dart';
import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';
import '../providers/codex_providers.dart';
import 'codex_ambient_shell.dart';
import 'codex_components.dart' show showCodexToast;

final _leadingIndentRegex = RegExp(r'(^|\n)( +)');
final _multiSpaceRegex = RegExp(r' {2,}');
final _whitespaceRegex = RegExp(r'\s+');

bool _isAnimatedEffect(CodexTextEffect e) => switch (e) {
  CodexTextEffect.shake ||
  CodexTextEffect.glitch ||
  CodexTextEffect.corrupted ||
  CodexTextEffect.drift ||
  CodexTextEffect.wave ||
  CodexTextEffect.pulse ||
  CodexTextEffect.flicker ||
  CodexTextEffect.breathe ||
  CodexTextEffect.prismatic ||
  CodexTextEffect.scramble ||
  CodexTextEffect.caesar => true,
  CodexTextEffect.bold ||
  CodexTextEffect.underline ||
  CodexTextEffect.crossed ||
  CodexTextEffect.highlight ||
  CodexTextEffect.shadow ||
  CodexTextEffect.spaced ||
  CodexTextEffect.smudge ||
  CodexTextEffect.whisper ||
  CodexTextEffect.crimson ||
  CodexTextEffect.glow ||
  CodexTextEffect.runic ||
  CodexTextEffect.morse ||
  CodexTextEffect.redacted ||
  CodexTextEffect.expunged => false,
};

bool _isFrameDynamicEffect(CodexTextEffect e) => switch (e) {
  CodexTextEffect.scramble ||
  CodexTextEffect.caesar ||
  CodexTextEffect.corrupted ||
  CodexTextEffect.wave ||
  CodexTextEffect.prismatic => true,
  _ => false,
};

class _CodexEffectClock extends InheritedWidget {
  const _CodexEffectClock({
    required this.controller,
    required this.discreteTick,
    required super.child,
  });

  final AnimationController? controller;
  final ValueListenable<int> discreteTick;

  static _CodexEffectClock? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CodexEffectClock>();

  @override
  bool updateShouldNotify(covariant _CodexEffectClock oldWidget) =>
      oldWidget.controller != controller ||
      oldWidget.discreteTick != discreteTick;
}

class CodexRichText extends StatefulWidget {
  const CodexRichText({
    super.key,
    required this.content,
    required this.baseFontSize,
    this.onLinkTap,
    this.paragraphSpacing = 12,
    this.viewerLevelOverride,
    this.maxLines,
    this.baseColorOverride,
    this.maxScaleFactor,
  });

  final String content;
  final double baseFontSize;
  final ValueChanged<CodexLogLink>? onLinkTap;
  final double paragraphSpacing;
  final int? viewerLevelOverride;
  final int? maxLines;
  final Color? baseColorOverride;
  final double? maxScaleFactor;

  @override
  State<CodexRichText> createState() => _CodexRichTextState();
}

class _CodexRichTextState extends State<CodexRichText>
    with SingleTickerProviderStateMixin {
  final List<TapGestureRecognizer> _recognizers = [];
  final ValueNotifier<int> _discreteTick = ValueNotifier<int>(0);
  AnimationController? _sharedCtrl;
  ScrollPosition? _scrollPosition;
  bool _inViewport = true;
  bool _viewportCheckScheduled = false;

  String? _cachedContent;
  int _leadingBlankLines = 0;
  int _trailingBlankLines = 0;
  bool _hasAnimatedEffects = false;
  List<({List<CodexStyledSegment> segments, int blankLinesAfter})>
  _cachedParagraphs = const [];

  // Cache resolved base TextStyles per (theme mode, baseFontSize, accent) so
  // GoogleFonts resolution is not repeated unnecessarily across builds.
  CodexThemeMode? _cachedMode;
  double? _cachedBaseSize;
  Color? _cachedPrimaryColor;
  Color? _cachedAccentColor;
  double? _cachedMaxScale;
  List<List<TextStyle>> _cachedSegmentStyles = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPos = Scrollable.maybeOf(context)?.position;
    if (nextPos != _scrollPosition) {
      _scrollPosition?.removeListener(_scheduleViewportCheck);
      _scrollPosition = nextPos;
      _scrollPosition?.addListener(_scheduleViewportCheck);
    }
    _ensureParsed();
    _syncClock();
    _scheduleViewportCheck();
  }

  @override
  void didUpdateWidget(covariant CodexRichText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.content != widget.content) {
      _ensureParsed();
      _syncClock();
      _scheduleViewportCheck();
    }
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_scheduleViewportCheck);
    _sharedCtrl?.dispose();
    _discreteTick.dispose();
    _disposeRecognizers();
    super.dispose();
  }

  void _ensureParsed() {
    if (_cachedContent == widget.content) return;
    _cachedContent = widget.content;
    _cachedMode = null; // Force style table refresh on new segments.
    final layout = CodexMarkup.splitParagraphLayout(widget.content);
    _leadingBlankLines = layout.leadingBlankLines;
    _trailingBlankLines = layout.trailingBlankLines;
    var hasAnim = false;
    _cachedParagraphs = [
      for (final b in layout.blocks)
        () {
          final segs = CodexMarkup.parse(b.text, dropOrphanClosers: true);
          if (!hasAnim) {
            for (final s in segs) {
              if (s.effects.any(_isAnimatedEffect)) {
                hasAnim = true;
                break;
              }
            }
          }
          return (segments: segs, blankLinesAfter: b.blankLinesAfter);
        }(),
    ];
    _hasAnimatedEffects = hasAnim;
  }

  void _onClockTick() {
    final ctrl = _sharedCtrl;
    if (ctrl == null) return;
    final nextTick = (ctrl.value * 12).floor().clamp(0, 11);
    if (nextTick != _discreteTick.value) {
      _discreteTick.value = nextTick;
    }
  }

  void _syncClock() {
    if (!_hasAnimatedEffects) {
      _sharedCtrl?.stop();
      return;
    }
    _sharedCtrl ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..addListener(_onClockTick);

    final disabled =
        CodexRenderModeScope.isSafeMode(context) ||
        _isWidgetTestBinding ||
        !_inViewport;
    if (disabled) {
      _sharedCtrl!.stop();
    } else if (!_sharedCtrl!.isAnimating) {
      _sharedCtrl!.repeat();
    }
  }

  void _scheduleViewportCheck() {
    if (!_hasAnimatedEffects || _isWidgetTestBinding || _viewportCheckScheduled) {
      return;
    }
    _viewportCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewportCheckScheduled = false;
      if (!mounted || !_hasAnimatedEffects) return;
      final ro = context.findRenderObject();
      if (ro is! RenderBox || !ro.hasSize || !ro.attached) return;
      final screenH = MediaQuery.maybeSizeOf(context)?.height ?? 900.0;
      final topLeft = ro.localToGlobal(Offset.zero);
      final bottom = topLeft.dy + ro.size.height;
      final visible = bottom >= -180.0 && topLeft.dy <= screenH + 180.0;
      if (visible != _inViewport) {
        _inViewport = visible;
        _syncClock();
      }
    });
  }

  static String _preserveInlineWhitespace(String raw) {
    final expandedTabs = raw.replaceAll('\t', '\u00A0\u00A0\u00A0\u00A0');
    return expandedTabs
        .replaceAllMapped(
          _leadingIndentRegex,
          (m) => '${m[1]}${'\u00A0' * m[2]!.length}',
        )
        .replaceAllMapped(_multiSpaceRegex, (m) => '\u00A0' * m[0]!.length);
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  void _ensureStylesResolved(CodexPalette p) {
    final primary = widget.baseColorOverride ?? p.textPrimary;
    if (_cachedMode == p.mode &&
        _cachedBaseSize == widget.baseFontSize &&
        _cachedPrimaryColor == primary &&
        _cachedAccentColor == p.accent &&
        _cachedMaxScale == widget.maxScaleFactor &&
        _cachedSegmentStyles.length == _cachedParagraphs.length) {
      return;
    }
    _cachedMode = p.mode;
    _cachedBaseSize = widget.baseFontSize;
    _cachedPrimaryColor = primary;
    _cachedAccentColor = p.accent;
    _cachedMaxScale = widget.maxScaleFactor;
    _cachedSegmentStyles = [
      for (final para in _cachedParagraphs)
        [
          for (final seg in para.segments) _resolveSegmentStyle(seg, p),
        ],
    ];
  }

  TextStyle _resolveSegmentStyle(CodexStyledSegment seg, CodexPalette p) {
    final font = seg.font ?? CodexFontFamily.garamond;
    var factor = seg.scale?.factor ?? 1.0;
    if (widget.maxScaleFactor != null && factor > widget.maxScaleFactor!) {
      factor = widget.maxScaleFactor!;
    }
    final scaledSize = widget.baseFontSize * factor;
    final defaultColor = widget.baseColorOverride ?? p.textPrimary;
    final baseColor = seg.color ?? (seg.link != null ? p.accent : defaultColor);
    var style = font.toTextStyle(baseColor, fontSize: scaledSize);

    if (seg.effects.contains(CodexTextEffect.bold)) {
      style = style.copyWith(fontWeight: FontWeight.w700);
    }

    if (seg.effects.contains(CodexTextEffect.spaced)) {
      style = style.copyWith(
        letterSpacing: (style.letterSpacing ?? 0.0) + 2.4,
      );
    }

    if (seg.effects.contains(CodexTextEffect.crimson)) {
      style = style.copyWith(
        color: Color.lerp(style.color ?? baseColor, p.danger, 0.80),
        shadows: [
          ...?style.shadows,
          Shadow(color: p.danger.withValues(alpha: 0.48), blurRadius: 6),
        ],
      );
    }

    if (seg.effects.contains(CodexTextEffect.whisper)) {
      style = style.copyWith(
        color: (style.color ?? baseColor).withValues(alpha: 0.56),
        fontStyle: FontStyle.italic,
      );
    }

    if (seg.effects.contains(CodexTextEffect.highlight)) {
      final markColor = seg.color ?? p.accent;
      style = style.copyWith(
        backgroundColor: markColor.withValues(alpha: 0.22),
      );
    }

    if (seg.effects.contains(CodexTextEffect.shadow)) {
      style = style.copyWith(
        shadows: [
          ...?style.shadows,
          Shadow(
            color: Colors.black.withValues(alpha: 0.65),
            offset: const Offset(1.5, 1.8),
            blurRadius: 2.5,
          ),
        ],
      );
    }

    if (seg.effects.contains(CodexTextEffect.smudge)) {
      final ink = style.color ?? baseColor;
      style = style.copyWith(
        color: ink.withValues(alpha: 0.82),
        shadows: [
          ...?style.shadows,
          Shadow(color: ink.withValues(alpha: 0.45), blurRadius: 4.5),
          Shadow(
            color: ink.withValues(alpha: 0.28),
            offset: const Offset(-0.7, 0.5),
            blurRadius: 2.5,
          ),
        ],
      );
    }

    if (seg.effects.contains(CodexTextEffect.glow)) {
      final aura =
          seg.color ?? (seg.link != null ? p.accent : AnomalyClass.cursed.color);
      // Dynamic glyphs re-rasterize on updates, so use a lightweight single
      // glow kernel when combined with animated character/wave effects.
      final hasFrameDynamic = seg.effects.any(_isFrameDynamicEffect);
      style = style.copyWith(
        color: Color.lerp(style.color ?? baseColor, aura, 0.25),
        shadows: [
          ...?style.shadows,
          Shadow(
            color: aura.withValues(alpha: 0.80),
            blurRadius: hasFrameDynamic ? 7 : 10,
          ),
          if (!hasFrameDynamic)
            Shadow(color: p.accent.withValues(alpha: 0.42), blurRadius: 18),
        ],
      );
    }

    final decorations = <TextDecoration>[
      if (seg.link != null || seg.effects.contains(CodexTextEffect.underline))
        TextDecoration.underline,
      if (seg.effects.contains(CodexTextEffect.crossed))
        TextDecoration.lineThrough,
    ];
    if (decorations.isNotEmpty) {
      style = style.copyWith(
        decoration: TextDecoration.combine(decorations),
        decorationColor: seg.link != null
            ? p.accent
            : (style.color ?? baseColor).withValues(alpha: 0.78),
        decorationThickness: seg.effects.contains(CodexTextEffect.crossed)
            ? 2.0
            : 1.4,
      );
    }

    if (seg.link != null) {
      style = style.copyWith(
        color: seg.color ?? p.accent,
        fontWeight: seg.link != null && !seg.effects.contains(CodexTextEffect.bold)
            ? FontWeight.w600
            : style.fontWeight,
      );
    }
    return style;
  }

  InlineSpan _buildSpan(
    CodexStyledSegment seg,
    TextStyle style,
    CodexPalette p, {
    required int viewerLevel,
  }) {
    final link = seg.link;
    final linkCallback = link != null && widget.onLinkTap != null
        ? () => widget.onLinkTap!(link)
        : null;

    final needsWidgetSpan = seg.effects.any(
      (e) => const {
        CodexTextEffect.shake,
        CodexTextEffect.glitch,
        CodexTextEffect.drift,
        CodexTextEffect.wave,
        CodexTextEffect.pulse,
        CodexTextEffect.flicker,
        CodexTextEffect.breathe,
        CodexTextEffect.prismatic,
        CodexTextEffect.scramble,
        CodexTextEffect.runic,
        CodexTextEffect.caesar,
        CodexTextEffect.morse,
        CodexTextEffect.redacted,
        CodexTextEffect.expunged,
        CodexTextEffect.corrupted,
      }.contains(e),
    );

    final renderedText = _preserveInlineWhitespace(seg.text);
    if (needsWidgetSpan) {
      final displayText = link != null ? '$renderedText ↗' : renderedText;
      return WidgetSpan(
        alignment: PlaceholderAlignment.baseline,
        baseline: TextBaseline.alphabetic,
        child: _CompositeEffectSpanWidget(
          text: displayText,
          baseStyle: style,
          effects: seg.effects,
          viewerLevel: viewerLevel,
          onTap: linkCallback,
        ),
      );
    }

    TapGestureRecognizer? recognizer;
    if (linkCallback != null) {
      recognizer = TapGestureRecognizer()..onTap = linkCallback;
      _recognizers.add(recognizer);
    }

    if (link != null) {
      return TextSpan(
        children: [
          TextSpan(text: renderedText, style: style, recognizer: recognizer),
          TextSpan(
            text: ' ↗',
            style: style.copyWith(
              fontSize: (style.fontSize ?? widget.baseFontSize) * 0.78,
              decoration: TextDecoration.none,
            ),
            recognizer: recognizer,
          ),
        ],
      );
    }

    return TextSpan(text: renderedText, style: style);
  }

  Widget _buildRichContent(CodexPalette p, int viewerLevel) {
    _ensureStylesResolved(p);
    final blankLineHeight = math.max(
      widget.paragraphSpacing,
      widget.baseFontSize * 1.55,
    );

    final Widget body;
    if (widget.maxLines != null) {
      final compactSpans = <InlineSpan>[];
      for (var i = 0; i < _cachedParagraphs.length; i++) {
        if (i > 0) compactSpans.add(const TextSpan(text: ' '));
        for (var j = 0; j < _cachedParagraphs[i].segments.length; j++) {
          compactSpans.add(
            _buildSpan(
              _cachedParagraphs[i].segments[j],
              _cachedSegmentStyles[i][j],
              p,
              viewerLevel: viewerLevel,
            ),
          );
        }
      }
      body = Text.rich(
        TextSpan(children: compactSpans),
        maxLines: widget.maxLines,
        overflow: TextOverflow.ellipsis,
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_leadingBlankLines > 0)
            SizedBox(height: blankLineHeight * _leadingBlankLines),
          for (var i = 0; i < _cachedParagraphs.length; i++) ...[
            Text.rich(
              TextSpan(
                children: [
                  for (var j = 0; j < _cachedParagraphs[i].segments.length; j++)
                    _buildSpan(
                      _cachedParagraphs[i].segments[j],
                      _cachedSegmentStyles[i][j],
                      p,
                      viewerLevel: viewerLevel,
                    ),
                ],
              ),
            ),
            if (i < _cachedParagraphs.length - 1 &&
                _cachedParagraphs[i].blankLinesAfter > 0)
              SizedBox(
                height: blankLineHeight * _cachedParagraphs[i].blankLinesAfter,
              ),
          ],
          if (_trailingBlankLines > 0)
            SizedBox(height: blankLineHeight * _trailingBlankLines),
        ],
      );
    }

    if (!_hasAnimatedEffects) return body;

    return _CodexEffectClock(
      controller: _sharedCtrl,
      discreteTick: _discreteTick,
      child: body,
    );
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    _ensureParsed();
    final p = context.codex;
    if (_cachedParagraphs.isEmpty) return const SizedBox.shrink();

    final overrideLevel = widget.viewerLevelOverride;
    if (overrideLevel != null) {
      return _buildRichContent(p, overrideLevel);
    }

    var hasProviderScope = false;
    try {
      ProviderScope.containerOf(context, listen: false);
      hasProviderScope = true;
    } catch (_) {
      hasProviderScope = false;
    }
    if (!hasProviderScope) {
      return _buildRichContent(p, 0);
    }

    return Consumer(
      builder: (_, ref, _) {
        final viewerLevel =
            ref.watch(currentUserProvider).valueOrNull?.hierarchyLevel ?? 0;
        return _buildRichContent(p, viewerLevel);
      },
    );
  }
}

bool get _isWidgetTestBinding =>
    WidgetsBinding.instance.runtimeType.toString().contains('Test');

class _CompositeEffectSpanWidget extends StatefulWidget {
  const _CompositeEffectSpanWidget({
    required this.text,
    required this.baseStyle,
    required this.effects,
    required this.viewerLevel,
    this.onTap,
  });

  final String text;
  final TextStyle baseStyle;
  final Set<CodexTextEffect> effects;
  final int viewerLevel;
  final VoidCallback? onTap;

  @override
  State<_CompositeEffectSpanWidget> createState() =>
      _CompositeEffectSpanWidgetState();
}

class _CompositeEffectSpanWidgetState extends State<_CompositeEffectSpanWidget> {
  bool _revealed = false;

  late String _compactSeed;
  final List<String?> _tickTextCache = List<String?>.filled(12, null);
  TextStyle? _cachedMonoStyle;
  CodexThemeMode? _cachedStyleMode;
  double? _cachedStyleSize;
  Widget? _cachedStaticChild;

  bool get _hasShake => widget.effects.contains(CodexTextEffect.shake);
  bool get _hasGlitch => widget.effects.contains(CodexTextEffect.glitch);
  bool get _hasDrift => widget.effects.contains(CodexTextEffect.drift);
  bool get _hasWave => widget.effects.contains(CodexTextEffect.wave);
  bool get _hasPulse => widget.effects.contains(CodexTextEffect.pulse);
  bool get _hasFlicker => widget.effects.contains(CodexTextEffect.flicker);
  bool get _hasBreathe => widget.effects.contains(CodexTextEffect.breathe);
  bool get _hasPrismatic => widget.effects.contains(CodexTextEffect.prismatic);
  bool get _hasScramble => widget.effects.contains(CodexTextEffect.scramble);
  bool get _hasRunic => widget.effects.contains(CodexTextEffect.runic);
  bool get _hasCaesar => widget.effects.contains(CodexTextEffect.caesar);
  bool get _hasMorse => widget.effects.contains(CodexTextEffect.morse);
  bool get _hasRedacted => widget.effects.contains(CodexTextEffect.redacted);
  bool get _hasExpunged => widget.effects.contains(CodexTextEffect.expunged);
  bool get _hasCorrupted => widget.effects.contains(CodexTextEffect.corrupted);
  bool get _hasClassified => _hasExpunged || _hasCorrupted;

  int get _requiredLevel {
    var maxLevel = 0;
    for (final fx in widget.effects) {
      final minLevel = fx.minRevealLevel;
      if (minLevel != null && minLevel > maxLevel) maxLevel = minLevel;
    }
    return maxLevel;
  }

  bool get _canRevealClassified =>
      !_hasClassified || widget.viewerLevel >= _requiredLevel;
  bool get _isRevealed => _revealed && _canRevealClassified;
  bool get _hasTapReveal =>
      _hasRedacted || _hasRunic || _hasMorse || _hasClassified;

  bool get _needsContinuousMotion =>
      _hasShake ||
      _hasDrift ||
      _hasPulse ||
      _hasFlicker ||
      _hasBreathe ||
      _hasPrismatic ||
      (_hasWave && !((_hasRedacted || _hasClassified) && !_isRevealed));

  bool get _needsDiscreteTicks =>
      _hasScramble ||
      _hasCaesar ||
      _hasGlitch ||
      (_hasCorrupted && !_isRevealed);

  @override
  void initState() {
    super.initState();
    _invalidateCaches();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureMonoStyleCache(context.codex);
  }

  @override
  void didUpdateWidget(covariant _CompositeEffectSpanWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_revealed && !_canRevealClassified) {
      _revealed = false;
    }
    if (oldWidget.text != widget.text ||
        oldWidget.effects != widget.effects ||
        oldWidget.baseStyle != widget.baseStyle ||
        oldWidget.viewerLevel != widget.viewerLevel) {
      _invalidateCaches();
      _ensureMonoStyleCache(context.codex);
    }
  }

  void _invalidateCaches() {
    _compactSeed = widget.text.replaceAll(_whitespaceRegex, '');
    if (_compactSeed.isEmpty) _compactSeed = 'CORRUPTED';
    _tickTextCache.fillRange(0, _tickTextCache.length, null);
    _cachedStaticChild = null;
  }

  void _ensureMonoStyleCache(CodexPalette p) {
    final fontSize = (widget.baseStyle.fontSize ?? 16.0) * 0.82;
    if (_cachedStyleMode == p.mode && _cachedStyleSize == fontSize) return;
    _cachedStyleMode = p.mode;
    _cachedStyleSize = fontSize;
    final badgeColor = _hasCorrupted ? AnomalyClass.cursed.color : p.danger;
    _cachedMonoStyle = CodexFontFamily.mono
        .toTextStyle(badgeColor, fontSize: fontSize)
        .copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.9);
    _cachedStaticChild = null;
  }

  String _compactCorruptionSample(int tick) {
    final scrambled = CodexCipher.toCorrupted(_compactSeed, tick);
    if (scrambled.length >= 4 && scrambled.length <= 8) return scrambled;
    if (scrambled.length > 8) return scrambled.substring(0, 8);
    return (scrambled + CodexCipher.toCorrupted('▓▒░∆', tick)).substring(0, 4);
  }

  String _resolveDisplayText(int tick) {
    final cached = _tickTextCache[tick];
    if (cached != null) return cached;

    late final String computed;
    if (_hasExpunged && !_isRevealed) {
      computed = '[DATA EXPUNGED]';
    } else if (_hasCorrupted && !_isRevealed) {
      computed = '[DATA CORRUPTED · ${_compactCorruptionSample(tick)}]';
    } else if (_hasScramble) {
      computed = CodexCipher.toJumbled(widget.text, tick);
    } else if (_hasCaesar) {
      final caesarShift = 5 + (tick ~/ 3) * 3;
      computed = CodexCipher.toCaesar(widget.text, caesarShift);
    } else if (_hasRunic && !_isRevealed) {
      computed = CodexCipher.toRunes(widget.text);
    } else if (_hasMorse && !_isRevealed) {
      computed = CodexCipher.toMorse(widget.text);
    } else {
      computed = widget.text;
    }
    _tickTextCache[tick] = computed;
    return computed;
  }

  TextStyle _resolveTextStyle(
    CodexPalette p, {
    required bool burst,
    Color? prismaticColor,
  }) {
    var style = widget.baseStyle;
    if (prismaticColor != null) {
      style = style.copyWith(color: prismaticColor);
    }

    if (_hasGlitch || (_hasCorrupted && !_isRevealed)) {
      final violet = AnomalyClass.cursed.color;
      final shift = burst ? 1.8 : 0.7;
      style = style.copyWith(
        shadows: [
          ...?style.shadows,
          Shadow(
            color: p.danger.withValues(alpha: burst ? 0.85 : 0.45),
            offset: Offset(-shift, 0),
          ),
          Shadow(
            color: violet.withValues(alpha: burst ? 0.85 : 0.45),
            offset: Offset(shift, 0),
          ),
        ],
      );
    }

    if (_hasClassified && !_isRevealed) {
      _ensureMonoStyleCache(p);
      style = _cachedMonoStyle!.copyWith(shadows: style.shadows);
    }

    if (_hasRedacted && !_isRevealed) {
      style = style.copyWith(color: Colors.transparent, shadows: const []);
    }
    return style;
  }

  Widget _buildTextLeaf(
    CodexPalette p, {
    required String text,
    required TextStyle style,
    AnimationController? waveListenable,
  }) {
    final showWave =
        _hasWave && !(_hasRedacted && !_isRevealed) && !(_hasClassified && !_isRevealed);
    Widget result = showWave
        ? _WaveText(
            text: text,
            style: style,
            phaseListenable: waveListenable,
          )
        : Text(text, style: style);

    if (_hasClassified && !_isRevealed) {
      final accent = _hasCorrupted ? AnomalyClass.cursed.color : p.danger;
      result = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _canRevealClassified
                ? Icons.lock_open_rounded
                : Icons.lock_outline_rounded,
            size: ((style.fontSize ?? 14) * 0.92).clamp(11.0, 15.0),
            color: accent.withValues(alpha: 0.9),
          ),
          const SizedBox(width: 4),
          Flexible(child: result),
        ],
      );
    }
    return result;
  }

  Widget _applyContinuousTransforms({
    required Widget child,
    required double v,
    required bool isAnimating,
    bool suppressFlicker = false,
  }) {
    if (!isAnimating) return child;
    final t = v * math.pi * 2;
    var dx = 0.0;
    var dy = 0.0;
    var opacity = 1.0;
    var scale = 1.0;

    if (_hasShake) {
      dx += math.sin(t * 9) * 1.1;
      dy += math.cos(t * 7) * 0.9;
    }
    if (_hasDrift) {
      dy += math.sin(t * 1.5) * 2.3;
    }
    if (_hasPulse) {
      opacity *= 0.50 + 0.50 * (0.5 + 0.5 * math.sin(t * 2));
    }
    if (!suppressFlicker && (_hasFlicker || (_hasCorrupted && !_isRevealed))) {
      final dip =
          (v > 0.14 && v < 0.18) ||
          (v > 0.51 && v < 0.54) ||
          (v > 0.83 && v < 0.88);
      opacity *= dip ? 0.36 : (0.82 + 0.18 * math.sin(t * 11));
    }
    if (_hasBreathe) {
      scale = 1.0 + math.sin(t * 2) * 0.045;
    }

    var out = child;
    if (opacity < 0.999) {
      out = Opacity(opacity: opacity.clamp(0.15, 1.0), child: out);
    }
    if ((scale - 1.0).abs() > 0.001) {
      out = Transform.scale(scale: scale, child: out);
    }
    if (dx != 0.0 || dy != 0.0) {
      out = Transform.translate(offset: Offset(dx, dy), child: out);
    }
    return out;
  }

  Widget _buildAnimatedContent(CodexPalette p) {
    final clock = _CodexEffectClock.maybeOf(context);
    final ctrl = clock?.controller;

    // 1. Static / un-animated fallback (or test environment with disabled anim)
    if (ctrl == null || (!_needsContinuousMotion && !_needsDiscreteTicks)) {
      _cachedStaticChild ??= _buildTextLeaf(
        p,
        text: _resolveDisplayText(0),
        style: _resolveTextStyle(p, burst: false),
      );
      return _cachedStaticChild!;
    }

    // 2. Discrete-only spans (e.g. Data Corrupted, Jumbled, Caesar, Glitch):
    //    Rebuild ONLY ~6 times per second instead of 60fps.
    if (_needsDiscreteTicks && !_needsContinuousMotion) {
      return RepaintBoundary(
        child: ValueListenableBuilder<int>(
          valueListenable: clock!.discreteTick,
          builder: (_, tick, _) {
            final isAnimating = ctrl.isAnimating;
            final effectiveTick = isAnimating ? tick : 0;
            final burst = isAnimating && (tick == 4 || tick == 8 || tick == 9);
            final dx = burst ? 1.2 : 0.0;
            final opacity =
                isAnimating && (_hasCorrupted && !_isRevealed) && (tick == 2 || tick == 6 || tick == 10)
                ? 0.62
                : 1.0;

            var child = _buildTextLeaf(
              p,
              text: _resolveDisplayText(effectiveTick),
              style: _resolveTextStyle(p, burst: burst),
            );
            if (opacity < 0.999) {
              child = Opacity(opacity: opacity, child: child);
            }
            if (dx != 0.0) {
              child = Transform.translate(offset: Offset(dx, 0), child: child);
            }
            return child;
          },
        ),
      );
    }

    // 3. Transform-only continuous spans (shake, drift, pulse, flicker, breathe)
    //    with static text & style: cache the inner Text leaf so 0 text layout
    //    or widget allocation occurs on animation ticks.
    if (!_needsDiscreteTicks && !_hasPrismatic && !_hasWave) {
      _cachedStaticChild ??= _buildTextLeaf(
        p,
        text: _resolveDisplayText(0),
        style: _resolveTextStyle(p, burst: false),
      );
      return RepaintBoundary(
        child: AnimatedBuilder(
          animation: ctrl,
          child: _cachedStaticChild,
          builder: (_, staticChild) => _applyContinuousTransforms(
            child: staticChild!,
            v: ctrl.value,
            isAnimating: ctrl.isAnimating,
          ),
        ),
      );
    }

    // 4. Wave + optional pure GPU transforms (zero glyph re-layout per frame via
    //    cached _WaveTextPainter).
    if (_hasWave && !_needsDiscreteTicks && !_hasPrismatic) {
      final waveLeaf = _buildTextLeaf(
        p,
        text: _resolveDisplayText(0),
        style: _resolveTextStyle(p, burst: false),
        waveListenable: ctrl,
      );
      final hasExtraTransforms =
          _hasShake || _hasDrift || _hasPulse || _hasFlicker || _hasBreathe;
      if (!hasExtraTransforms) {
        return RepaintBoundary(child: waveLeaf);
      }
      return RepaintBoundary(
        child: AnimatedBuilder(
          animation: ctrl,
          child: waveLeaf,
          builder: (_, staticWave) => _applyContinuousTransforms(
            child: staticWave!,
            v: ctrl.value,
            isAnimating: ctrl.isAnimating,
          ),
        ),
      );
    }

    // 5. Combined continuous + discrete / prismatic spans.
    var lastDiscreteTick = -1;
    Widget? lastTextLeaf;
    Color? lastPrismaticColor;

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: ctrl,
        builder: (_, _) {
          final isAnimating = ctrl.isAnimating;
          final v = ctrl.value;
          final tick = isAnimating ? (v * 12).floor().clamp(0, 11) : 0;
          final burst =
              isAnimating &&
              (_hasGlitch || (_hasCorrupted && !_isRevealed)) &&
              ((v > 0.72 && v < 0.79) || (v > 0.34 && v < 0.38));

          final prismaticColor = _hasPrismatic && isAnimating
              ? HSLColor.fromAHSL(1.0, (v * 360) % 360, 0.74, 0.66).toColor()
              : null;

          // Quantize prismatic updates alongside discrete ticks if combined
          // with changing cipher text so we don't reshape glyphs 60x/sec.
          final needsNewLeaf =
              lastTextLeaf == null ||
              tick != lastDiscreteTick ||
              (_hasPrismatic &&
                  !_needsDiscreteTicks &&
                  prismaticColor != lastPrismaticColor);

          if (needsNewLeaf) {
            lastDiscreteTick = tick;
            lastPrismaticColor = prismaticColor;
            lastTextLeaf = _buildTextLeaf(
              p,
              text: _resolveDisplayText(tick),
              style: _resolveTextStyle(
                p,
                burst: burst,
                prismaticColor: prismaticColor,
              ),
              waveListenable: ctrl,
            );
          }

          var res = _applyContinuousTransforms(
            child: lastTextLeaf!,
            v: v,
            isAnimating: isAnimating,
          );
          if (burst) {
            res = Transform.translate(offset: const Offset(1.2, 0), child: res);
          }
          return res;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    var content = _buildAnimatedContent(p);

    if (_hasClassified) {
      final accent = _hasCorrupted ? AnomalyClass.cursed.color : p.danger;
      content = Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: _isRevealed
              ? p.pillSurface.withValues(alpha: 0.45)
              : p.surface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: _isRevealed
                ? AnomalyClass.beneficial.color.withValues(alpha: 0.65)
                : accent.withValues(alpha: 0.78),
          ),
        ),
        child: content,
      );
    } else if (_hasRedacted) {
      content = Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: _isRevealed
              ? p.pillSurface.withValues(alpha: 0.45)
              : p.textPrimary.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: _isRevealed ? p.danger.withValues(alpha: 0.45) : p.border,
          ),
        ),
        child: content,
      );
    }

    final interactive = _hasTapReveal || widget.onTap != null;
    if (!interactive) return content;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () {
          if (_hasClassified && !_canRevealClassified) {
            showCodexToast(
              context,
              'Clearance Level $_requiredLevel+ required to reveal classified data.',
            );
            return;
          }
          if (_hasTapReveal && !_isRevealed) {
            setState(() {
              _revealed = true;
              _invalidateCaches();
            });
          } else if (widget.onTap != null) {
            widget.onTap!();
          } else if (_hasClassified) {
            setState(() {
              _revealed = false;
              _invalidateCaches();
            });
          }
        },
        child: content,
      ),
    );
  }
}

class _WaveGlyphSlot {
  const _WaveGlyphSlot({
    required this.painter,
    required this.offset,
    required this.charIndex,
  });

  final TextPainter painter;
  final Offset offset;
  final int charIndex;
}

class _WaveText extends StatefulWidget {
  const _WaveText({
    required this.text,
    required this.style,
    this.phaseListenable,
  });

  final String text;
  final TextStyle style;
  final AnimationController? phaseListenable;

  @override
  State<_WaveText> createState() => _WaveTextState();
}

class _WaveTextState extends State<_WaveText> {
  String? _laidOutText;
  TextStyle? _laidOutStyle;
  double? _laidOutMaxWidth;
  List<_WaveGlyphSlot> _slots = const [];
  Size _totalSize = Size.zero;
  double _baseline = 0.0;

  @override
  void dispose() {
    _disposePainters();
    super.dispose();
  }

  void _disposePainters() {
    for (final slot in _slots) {
      slot.painter.dispose();
    }
    _slots = const [];
  }

  void _ensureLayout(double maxWidth) {
    if (_laidOutText == widget.text &&
        _laidOutStyle == widget.style &&
        _laidOutMaxWidth == maxWidth) {
      return;
    }
    _disposePainters();
    _laidOutText = widget.text;
    _laidOutStyle = widget.style;
    _laidOutMaxWidth = maxWidth;

    final spacePainter = TextPainter(
      text: TextSpan(text: ' ', style: widget.style),
      textDirection: TextDirection.ltr,
    )..layout();
    final spaceW = spacePainter.width;
    final lineH = math.max(spacePainter.height, (widget.style.fontSize ?? 16) * 1.3);
    final rawBaseline = spacePainter.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    _baseline = (rawBaseline > 0 ? rawBaseline : lineH * 0.8) + 2.4;
    spacePainter.dispose();

    final tokens = widget.text.split(' ');
    final slots = <_WaveGlyphSlot>[];
    var cursorX = 0.0;
    var cursorY = 0.0;
    var maxUsedWidth = 0.0;
    var charIndex = 0;

    for (var w = 0; w < tokens.length; w++) {
      final word = tokens[w];
      final wordPainters = <({TextPainter painter, int charIndex})>[];
      var wordW = 0.0;
      for (final rune in word.runes) {
        final tp = TextPainter(
          text: TextSpan(text: String.fromCharCode(rune), style: widget.style),
          textDirection: TextDirection.ltr,
        )..layout();
        wordPainters.add((painter: tp, charIndex: charIndex++));
        wordW += tp.width;
      }

      if (maxWidth.isFinite && cursorX > 0 && cursorX + wordW > maxWidth) {
        cursorX = 0.0;
        cursorY += lineH;
      }

      for (final item in wordPainters) {
        slots.add(
          _WaveGlyphSlot(
            painter: item.painter,
            offset: Offset(cursorX, cursorY),
            charIndex: item.charIndex,
          ),
        );
        cursorX += item.painter.width;
      }
      if (cursorX > maxUsedWidth) maxUsedWidth = cursorX;

      if (w < tokens.length - 1) {
        charIndex++;
        cursorX += spaceW;
      }
    }

    _slots = slots;
    _totalSize = Size(
      math.max(1.0, maxUsedWidth),
      math.max(lineH, cursorY + lineH) + 5.0,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.text,
      child: LayoutBuilder(
        builder: (_, constraints) {
          final maxW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : double.infinity;
          _ensureLayout(maxW);
          return Baseline(
            baseline: _baseline,
            baselineType: TextBaseline.alphabetic,
            child: RepaintBoundary(
              child: CustomPaint(
                size: _totalSize,
                painter: _WaveTextPainter(
                  slots: _slots,
                  phaseListenable: widget.phaseListenable,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WaveTextPainter extends CustomPainter {
  _WaveTextPainter({
    required this.slots,
    required this.phaseListenable,
  }) : super(repaint: phaseListenable);

  final List<_WaveGlyphSlot> slots;
  final AnimationController? phaseListenable;

  @override
  void paint(Canvas canvas, Size size) {
    final ctrl = phaseListenable;
    final phase =
        (ctrl != null && ctrl.isAnimating) ? ctrl.value * math.pi * 2 : 0.0;
    for (final slot in slots) {
      final dy = phase == 0.0
          ? 0.0
          : math.sin(phase * 2 + slot.charIndex * 0.55) * 2.4;
      slot.painter.paint(canvas, Offset(slot.offset.dx, slot.offset.dy + dy + 2.4));
    }
  }

  @override
  bool shouldRepaint(covariant _WaveTextPainter oldDelegate) =>
      !identical(oldDelegate.slots, slots) ||
      oldDelegate.phaseListenable != phaseListenable;
}
