import 'package:codex_catalouge/core/markup/codex_markup.dart';
import 'package:codex_catalouge/core/theme/codex_tokens.dart';
import 'package:codex_catalouge/models/artifact.dart';
import 'package:codex_catalouge/models/lore_config.dart';
import 'package:codex_catalouge/models/lore_entry.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CodexMarkup parser & utilities', () {
    test('parses font, size, stacked effects, and hyperlink tags', () {
      const input =
          'Before [fx=glow,glitch][fx=shake][font=cinzel][size=lg][link=entities:seed_ent_001]EXAMPLE 111[/link][/size][/font][/fx][/fx] after';
      final segments = CodexMarkup.parse(input);

      expect(segments.length, 3);
      expect(segments[0].text, 'Before ');
      expect(segments[0].effects, isEmpty);

      final linked = segments[1];
      expect(linked.text, 'EXAMPLE 111');
      expect(
        linked.effects,
        const {
          CodexTextEffect.glow,
          CodexTextEffect.glitch,
          CodexTextEffect.shake,
        },
      );
      expect(linked.font, CodexFontFamily.cinzel);
      expect(linked.scale, CodexTextScale.lg);
      expect(
        linked.link,
        const CodexLogLink(
          division: ArchiveDivision.entities,
          entryId: 'seed_ent_001',
        ),
      );

      expect(segments[2].text, ' after');
      expect(segments[2].link, isNull);
    });

    test('parses new jumbled, drift, pulse, crossed, and crimson effects', () {
      const input =
          '[font=mono][fx=scramble,drift,pulse,crossed,crimson]Forbidden Name[/fx][/font]';
      final segments = CodexMarkup.parse(input);
      expect(segments.length, 1);
      expect(segments.first.font, CodexFontFamily.mono);
      expect(
        segments.first.effects,
        const {
          CodexTextEffect.scramble,
          CodexTextEffect.drift,
          CodexTextEffect.pulse,
          CodexTextEffect.crossed,
          CodexTextEffect.crimson,
        },
      );
    });

    test('parses color tag and all 6 static effects, replacing colors without stacking', () {
      const input =
          '[color=#6FAE7A][fx=bold,underline,highlight,shadow,spaced,smudge]Emerald Seal[/fx][/color]';
      final segments = CodexMarkup.parse(input);
      expect(segments.length, 1);
      expect(segments.first.color, const Color(0xFF6FAE7A));
      expect(
        segments.first.effects,
        const {
          CodexTextEffect.bold,
          CodexTextEffect.underline,
          CodexTextEffect.highlight,
          CodexTextEffect.shadow,
          CodexTextEffect.spaced,
          CodexTextEffect.smudge,
        },
      );

      // Switching color replaces enclosing [color=...] instead of stacking two colors
      const initial = TextEditingValue(
        text: 'Painted Text',
        selection: TextSelection(baseOffset: 0, extentOffset: 12),
      );
      final gold = CodexMarkup.applySingleOrReplaceTag(
        initial,
        tagName: 'color',
        tagValue: '#D2A94C',
      );
      expect(gold.text, '[color=#D2A94C]Painted Text[/color]');

      final sage = CodexMarkup.applySingleOrReplaceTag(
        gold,
        tagName: 'color',
        tagValue: '#6FAE7A',
      );
      expect(sage.text, '[color=#6FAE7A]Painted Text[/color]');

      final reset = CodexMarkup.applySingleOrReplaceTag(
        sage,
        tagName: 'color',
        tagValue: null,
      );
      expect(reset.text, 'Painted Text');
    });

    test('parses expanded dynamic & cipher effects and transforms via CodexCipher', () {
      const input =
          '[fx=wave,flicker,breathe,prismatic,runic,caesar,morse]Key[/fx]';
      final segments = CodexMarkup.parse(input);
      expect(segments.length, 1);
      expect(
        segments.first.effects,
        const {
          CodexTextEffect.wave,
          CodexTextEffect.flicker,
          CodexTextEffect.breathe,
          CodexTextEffect.prismatic,
          CodexTextEffect.runic,
          CodexTextEffect.caesar,
          CodexTextEffect.morse,
        },
      );

      expect(CodexCipher.toCaesar('Abc Z!', 3), 'Def C!');
      expect(CodexCipher.toMorse('SOS'), '··· −−− ···');
      expect(CodexCipher.toRunes('Hi World').length, 'Hi World'.length);
      expect(CodexCipher.toRunes('Hi World')[2], ' ');
      expect(CodexCipher.toJumbled('A B', 1)[1], ' ');
      expect(CodexCipher.toJumbled('ABC', 1), isNot('ABC'));
    });

    test('single-font and single-size replacement never stacks two fonts or two sizes', () {
      // Apply Cinzel, then switch to Mono on the still-selected prose
      const initial = TextEditingValue(
        text: 'Arcane script',
        selection: TextSelection(baseOffset: 0, extentOffset: 13),
      );
      final withCinzel = CodexMarkup.applySingleOrReplaceTag(
        initial,
        tagName: 'font',
        tagValue: 'cinzel',
      );
      expect(withCinzel.text, '[font=cinzel]Arcane script[/font]');

      final switchedToMono = CodexMarkup.applySingleOrReplaceTag(
        withCinzel,
        tagName: 'font',
        tagValue: 'mono',
      );
      expect(switchedToMono.text, '[font=mono]Arcane script[/font]');

      // Reset font with tagValue: null
      final clearedFont = CodexMarkup.applySingleOrReplaceTag(
        switchedToMono,
        tagName: 'font',
        tagValue: null,
      );
      expect(clearedFont.text, 'Arcane script');

      // Apply size while stacked effects wrap the same selection
      final withEffects = CodexMarkup.applySingleOrReplaceTag(
        clearedFont,
        tagName: 'fx',
        tagValue: 'glow,glitch',
      );
      final withLg = CodexMarkup.applySingleOrReplaceTag(
        withEffects,
        tagName: 'size',
        tagValue: 'lg',
      );
      final switchedSm = CodexMarkup.applySingleOrReplaceTag(
        withLg,
        tagName: 'size',
        tagValue: 'sm',
      );
      expect(
        switchedSm.text,
        '[fx=glow,glitch][size=sm]Arcane script[/size][/fx]',
      );
    });

    test('degrades gracefully on unknown or unmatched tags and strips valid tags', () {
      const raw = 'Stay [fx=unknown]calm[/fx] and [fx=whisper]listen[/fx]';
      final stripped = CodexMarkup.stripTags(raw);
      expect(stripped, 'Stay [fx=unknown]calm[/fx] and listen');

      final unmatched = CodexMarkup.parse('Hello [/fx] world');
      expect(unmatched.map((s) => s.text).join(), 'Hello [/fx] world');
    });

    test('applyTagToSelection wraps selected prose or inserts placeholder', () {
      const initial = TextEditingValue(
        text: 'Witnessed EXAMPLE 111 yesterday.',
        selection: TextSelection(baseOffset: 10, extentOffset: 21),
      );
      final wrapped = CodexMarkup.applyTagToSelection(
        initial,
        openTag: '[link=entities:seed_ent_001]',
        closeTag: '[/link]',
      );
      expect(
        wrapped.text,
        'Witnessed [link=entities:seed_ent_001]EXAMPLE 111[/link] yesterday.',
      );
      expect(wrapped.selection.textInside(wrapped.text), 'EXAMPLE 111');
    });
  });

  group('Artifact description & sectionOrder serialization', () {
    test('round-trips description and custom sectionOrder via toMap / fromMap', () {
      final art = Artifact(
        id: 'art_desc',
        artifactNumber: 777,
        title: 'Whispering Bell',
        description: 'Records the third vault incident and links to Entity 001.',
        anomalyClass: AnomalyClass.cursed,
        historicalOrigin: '1920s London',
        discovererPerspective: 'Scribe',
        adventurerRecoveryNote: 'Recovered intact.',
        clairvoyanceName: 'Seer',
        chapterContent: 'Body',
        sectionOrder: const [
          ArtifactSection.chapter,
          ArtifactSection.recovery,
          ArtifactSection.illustration,
          ArtifactSection.description,
        ],
        authorId: 'u1',
        updatedAt: DateTime(2026),
      );

      final decoded = Artifact.fromMap('art_desc', art.toMap());
      expect(
        decoded.description,
        'Records the third vault incident and links to Entity 001.',
      );
      expect(decoded.historicalOrigin, '1920s London');
      expect(decoded.sectionOrder, const [
        ArtifactSection.chapter,
        ArtifactSection.recovery,
        ArtifactSection.illustration,
        ArtifactSection.description,
      ]);

      final legacyDecoded = Artifact.fromMap('art_old', {'title': 'Old Relic'});
      expect(legacyDecoded.description, '');
      expect(legacyDecoded.sectionOrder, kDefaultArtifactSectionOrder);
    });

    test('splitParagraphsWithSpacing preserves exact count of blank lines between text', () {
      const sample = 'Line 1\nLine 2\n\nOne blank\n\n\nTwo blanks\n  \n\n\n\nFour blanks';
      final blocks = CodexMarkup.splitParagraphsWithSpacing(sample);

      expect(blocks, hasLength(4));
      expect(blocks[0].text, 'Line 1\nLine 2');
      expect(blocks[0].blankLinesAfter, 1);
      expect(blocks[1].text, 'One blank');
      expect(blocks[1].blankLinesAfter, 2);
      expect(blocks[2].text, 'Two blanks');
      expect(blocks[2].blankLinesAfter, 4);
      expect(blocks[3].text, 'Four blanks');
      expect(blocks[3].blankLinesAfter, 0);
    });

    test('splitParagraphLayout preserves leading/trailing blank lines and horizontal space indentation', () {
      const indented = '\n\n          [fx=whisper,bold]help[/fx]\n    second     gap\n';
      final layout = CodexMarkup.splitParagraphLayout(indented);

      expect(layout.leadingBlankLines, 2);
      expect(layout.trailingBlankLines, 1);
      expect(layout.blocks, hasLength(1));
      expect(
        layout.blocks.single.text,
        '          [fx=whisper,bold]help[/fx]\n    second     gap',
      );
    });

    test('inspectSelectionStyles and applyCompositeFormatting combine and update tags cleanly', () {
      const initial = TextEditingValue(
        text: 'The crimson lantern burned.',
        selection: TextSelection(baseOffset: 4, extentOffset: 19),
      );

      final initialStyles = CodexMarkup.inspectSelectionStyles(initial);
      expect(initialStyles.selectedPlainText, 'crimson lantern');
      expect(initialStyles.font, isNull);
      expect(initialStyles.effects, isEmpty);

      final styled = CodexMarkup.applyCompositeFormatting(
        initial,
        replacementText: initialStyles.selectedPlainText,
        font: CodexFontFamily.cinzel,
        size: CodexTextScale.lg,
        color: const Color(0xFFD0604A),
        effects: {CodexTextEffect.bold, CodexTextEffect.glow},
      );

      expect(
        styled.text,
        'The [font=cinzel][size=lg][color=#D0604A][fx=bold,glow]crimson lantern[/fx][/color][/size][/font] burned.',
      );
      expect(styled.selection.textInside(styled.text), 'crimson lantern');

      // Re-inspecting the inner selection reads back all active tags.
      final reinspected = CodexMarkup.inspectSelectionStyles(styled);
      expect(reinspected.selectedPlainText, 'crimson lantern');
      expect(reinspected.font, CodexFontFamily.cinzel);
      expect(reinspected.size, CodexTextScale.lg);
      expect(reinspected.color?.toARGB32(), 0xFFD0604A);
      expect(
        reinspected.effects,
        {CodexTextEffect.bold, CodexTextEffect.glow},
      );

      // Clearing all styles removes all enclosing tags cleanly.
      final cleared = CodexMarkup.applyCompositeFormatting(
        styled,
        replacementText: 'crimson lantern',
      );
      expect(cleared.text, 'The crimson lantern burned.');
      expect(cleared.selection.textInside(cleared.text), 'crimson lantern');
    });
  });

  group('Dynamic AnomalyClass resolution & serialization', () {
    test('AnomalyClass resolves qualified labels and swaps base tier cleanly', () {
      expect(
        AnomalyClass.fromString('Beneficial/Limited'),
        AnomalyClass.beneficial,
      );
      expect(
        AnomalyClass.fromString('Cursed / Non-Discriminatory'),
        AnomalyClass.cursed,
      );
      expect(
        AnomalyClass.fromString('Harmless/Conditional'),
        AnomalyClass.harmless,
      );
      expect(
        AnomalyClass.fromString('Dangerous/Uncontained'),
        AnomalyClass.dangerous,
      );

      expect(
        AnomalyClass.applyBaseSelection(
          'Beneficial/Limited',
          AnomalyClass.cursed,
        ),
        'Cursed/Limited',
      );
      expect(
        AnomalyClass.applyBaseSelection(
          'Beneficial / Limited',
          AnomalyClass.dangerous,
        ),
        'Dangerous / Limited',
      );
      expect(
        AnomalyClass.applyBaseSelection('Completely Custom', AnomalyClass.harmless),
        'Harmless',
      );
    });

    test('Artifact preserves dynamic anomalyClassLabel across map & revision round-trips', () {
      final art = Artifact(
        id: 'art_dyn',
        title: 'Hollow Dial',
        description: 'Records conditional time slips.',
        anomalyClass: AnomalyClass.cursed,
        anomalyClassLabel: 'Cursed/Non-Discriminatory',
        historicalOrigin: 'Rome',
        discovererPerspective: 'Scribe',
        adventurerRecoveryNote: 'Recovered intact.',
        clairvoyanceName: 'Seer',
        chapterContent: 'Body',
        authorId: 'u1',
        updatedAt: DateTime(2026),
      );

      final encoded = art.toMap();
      expect(encoded['anomalyClass'], 'Cursed/Non-Discriminatory');

      final decoded = Artifact.fromMap('art_dyn', encoded);
      expect(decoded.anomalyClass, AnomalyClass.cursed);
      expect(decoded.anomalyClassDisplay, 'Cursed/Non-Discriminatory');

      final revised = decoded.copyWith(
        hasPendingRevision: true,
        pendingRevision: {'anomalyClass': 'Beneficial/Limited'},
      ).withPendingRevision();
      expect(revised.anomalyClass, AnomalyClass.beneficial);
      expect(revised.anomalyClassDisplay, 'Beneficial/Limited');

      expect(AnomalyClass.tryFromString('???'), isNull);
      expect(
        AnomalyClass.colorForLabel('???'),
        AnomalyClass.unclassifiedColor,
      );
      final unknownClassArt = Artifact.fromMap('art_unk', {
        'title': 'The Alpha Prophecies',
        'anomalyClass': '???',
      });
      expect(unknownClassArt.anomalyClassDisplay, '???');
      expect(unknownClassArt.matchedBaseAnomalyClass, isNull);
      expect(unknownClassArt.anomalyClassColor, AnomalyClass.unclassifiedColor);
    });
  });

  group('Data Expunged & Data Corrupted markup utilities', () {
    test('parses expunged and corrupted effects as Level 5+ classified', () {
      expect(CodexTextEffect.expunged.isClassified, isTrue);
      expect(CodexTextEffect.expunged.minRevealLevel, 5);
      expect(CodexTextEffect.corrupted.isClassified, isTrue);
      expect(CodexTextEffect.corrupted.minRevealLevel, 5);

      const raw =
          'Agent [fx=expunged]Vance[/fx] breached [fx=bold,corrupted]Sector 9[/fx].';
      final segs = CodexMarkup.parse(raw);
      expect(segs[1].text, 'Vance');
      expect(segs[1].effects, {CodexTextEffect.expunged});
      expect(segs[3].text, 'Sector 9');
      expect(segs[3].effects, {CodexTextEffect.bold, CodexTextEffect.corrupted});

      expect(
        CodexMarkup.stripTags(raw),
        'Agent Vance breached Sector 9.',
      );
      expect(
        CodexMarkup.stripTags(raw, maskClassified: true),
        'Agent [DATA EXPUNGED] breached [DATA CORRUPTED].',
      );
    });

    test('wrapOccurrences auto-masks specific letters cleanly without touching markup tags', () {
      const value = TextEditingValue(
        text: 'Agent [font=cinzel]Vance[/font] met [fx=expunged]Vance[/fx] at Vault.',
        selection: TextSelection.collapsed(offset: 0),
      );
      final maskedWord = CodexMarkup.wrapOccurrences(
        value,
        target: 'Vance',
        effect: CodexTextEffect.expunged,
      );
      expect(
        maskedWord.text,
        'Agent [font=cinzel][fx=expunged]Vance[/fx][/font] met [fx=expunged]Vance[/fx] at Vault.',
      );

      // Single specific letter masking across plain words.
      const singleLetter = TextEditingValue(
        text: 'Secret Seal',
        selection: TextSelection(baseOffset: 0, extentOffset: 6),
      );
      final maskedLetter = CodexMarkup.wrapOccurrences(
        singleLetter,
        target: 'e',
        effect: CodexTextEffect.corrupted,
        caseSensitive: true,
      );
      expect(
        maskedLetter.text,
        'S[fx=corrupted]e[/fx]cr[fx=corrupted]e[/fx]t Seal',
      );

      expect(CodexCipher.toExpunged('Ab c'), '██ █');
      expect(CodexCipher.toCorrupted('Ab c', 2).length, 4);
      expect(CodexCipher.toCorrupted('Ab c', 2)[2], ' ');
    });
  });

  group('Artifact customizable sections (titles, hidden, redacted caption)', () {
    test('round-trips sectionTitles, hiddenSections, and redactedIllustrationText cleanly', () {
      final art = Artifact(
        id: 'art_custom_sec',
        title: 'The Alpha Prophecies',
        description: 'Records [fx=expunged]Oracle Zero[/fx].',
        anomalyClass: AnomalyClass.cursed,
        anomalyClassLabel: '???',
        historicalOrigin: '???',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: '',
        clairvoyanceName: 'Seer',
        chapterContent: 'Opening verse.',
        sectionTitles: const {
          'description': 'Prophetic Mandate',
          'illustration': 'Astral Seal',
          'recovery': 'Origin Ledger',
        },
        hiddenSections: const {ArtifactSection.recovery},
        redactedIllustrationText: '[SEALED BY COUNCIL]',
        authorId: 'u1',
        updatedAt: DateTime(2026),
      );

      final decoded = Artifact.fromMap('art_custom_sec', art.toMap());
      expect(decoded.readerTitleFor(ArtifactSection.description), 'Prophetic Mandate');
      expect(decoded.readerTitleFor(ArtifactSection.illustration), 'Astral Seal');
      expect(decoded.isSectionHidden(ArtifactSection.recovery), isTrue);
      expect(decoded.isSectionHidden(ArtifactSection.description), isFalse);
      expect(decoded.customRedactedCaption, '[SEALED BY COUNCIL]');

      final featured = FeaturedChapterEntry.fromArtifact(decoded);
      expect(featured.synopsis, 'Records [DATA EXPUNGED].');

      final withHiddenDesc = decoded.copyWith(
        hiddenSections: const {ArtifactSection.description},
      );
      expect(
        FeaturedChapterEntry.fromArtifact(withHiddenDesc).synopsis,
        'Opening verse.',
      );

      final revised = decoded.copyWith(
        hasPendingRevision: true,
        pendingRevision: {
          'sectionTitles': {
            'description': 'Revised Heading',
            'memorandums': 'Archival Addenda',
            'memorandum_0': 'Overseer Note',
          },
          'hiddenSections': ['illustration', 'recovery'],
          'memorandumsHidden': true,
          'redactedIllustrationText': '',
        },
      ).withPendingRevision();
      expect(revised.readerTitleFor(ArtifactSection.description), 'Revised Heading');
      expect(revised.memorandumsSectionTitle, 'Archival Addenda');
      expect(revised.memorandumTitleAt(0), 'Overseer Note');
      expect(revised.isSectionHidden(ArtifactSection.illustration), isTrue);
      expect(revised.memorandumsHidden, isTrue);
      expect(revised.customRedactedCaption, isNull);

      final lore = LoreEntry(
        id: 'lore_memo_custom',
        division: ArchiveDivision.entities,
        entryCode: 'E-099',
        title: 'The Keeper',
        classification: 'Keter',
        originOrDomain: 'Void',
        summary: 'Summary.',
        dossierContent: 'Body.',
        memorandums: const ['Updated field report'],
        sectionTitles: const {
          'memorandums': 'COUNCIL BRIEFINGS',
          'memorandum_0': 'INTERVIEW A',
        },
        memorandumsHidden: true,
        updatedAt: DateTime(2026),
      );
      final decodedLore = LoreEntry.fromMap(
        'lore_memo_custom',
        ArchiveDivision.entities,
        lore.toMap(),
      );
      expect(decodedLore.memorandumsSectionTitle, 'COUNCIL BRIEFINGS');
      expect(decodedLore.sectionTitles['memorandum_0'], 'INTERVIEW A');
      expect(decodedLore.memorandumsHidden, isTrue);
    });
  });

  group('Broken markup tag repair & split-boundary editing', () {
    test('drops orphan closing tags when dropOrphanClosers is enabled and repairs broken text', () {
      const broken =
          '[font=cinzel][size=xl][color=#A679CF]\n'
          '[fx=bold,wave]Nothing is true,[/fx][/color][/size][/font]\n'
          '[fx=scramble]??????[/fx][/color][/size][/font][fx=corrupted]??????[/fx][/color][/size]\n'
          '[fx=corrupted]???????[/fx][/size][/size]';

      final parsed = CodexMarkup.parse(broken, dropOrphanClosers: true);
      final plain = parsed.map((s) => s.text).join();
      expect(plain.contains('[/color]'), isFalse);
      expect(plain.contains('[/size]'), isFalse);
      expect(plain.contains('[/font]'), isFalse);

      expect(CodexMarkup.hasBrokenTags(broken), isTrue);
      final repaired = CodexMarkup.repairBrokenTags(broken);
      expect(CodexMarkup.hasBrokenTags(repaired), isFalse);
      expect(repaired.contains('Nothing is true,'), isTrue);
      expect(repaired.contains('[fx=scramble]??????[/fx]'), isTrue);
    });

    test('partial boundary formatting preserves split outer style tags without stranding closers', () {
      const source = TextEditingValue(
        text: '[color=#A679CF]Hello World[/color]',
        selection: TextSelection(baseOffset: 0, extentOffset: 20),
      );
      expect(source.selection.textInside(source.text), '[color=#A679CF]Hello');

      final updated = CodexMarkup.applyCompositeFormatting(
        source,
        replacementText: 'Hello',
        color: const Color(0xFFD2A94C),
      );

      expect(CodexMarkup.hasBrokenTags(updated.text), isFalse);
      expect(
        updated.text,
        '[color=#D2A94C]Hello[/color][color=#A679CF] World[/color]',
      );
    });
  });
}
