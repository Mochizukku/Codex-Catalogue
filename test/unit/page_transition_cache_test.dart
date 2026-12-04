import 'package:codex_catalouge/core/startup/codex_preloader.dart';
import 'package:codex_catalouge/core/theme/codex_tokens.dart';
import 'package:codex_catalouge/widgets/codex_page_transition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    CodexPreloader.clearAnimationCaches();
  });

  test('PageTransitionCache warms up GPU textures per theme mode and clears cleanly', () {
    expect(PageTransitionCache.isWarmedFor(CodexThemeMode.dark), isFalse);

    PageTransitionCache.warmUp(CodexPalette.dark);
    expect(PageTransitionCache.isWarmedFor(CodexThemeMode.dark), isTrue);

    final darkBundle = PageTransitionCache.bundleFor(CodexPalette.dark);
    expect(darkBundle.seamSweepImage.width, 96);
    expect(darkBundle.seamSweepImage.height, 256);
    expect(darkBundle.sigilCrestImage.width, 160);
    expect(darkBundle.runeSprites, hasLength(10));

    PageTransitionCache.warmUp(CodexPalette.light);
    PageTransitionCache.warmUp(CodexPalette.papyrus);
    expect(PageTransitionCache.isWarmedFor(CodexThemeMode.light), isTrue);
    expect(PageTransitionCache.isWarmedFor(CodexThemeMode.papyrus), isTrue);

    CodexPreloader.clearAnimationCaches();
    expect(PageTransitionCache.isWarmedFor(CodexThemeMode.dark), isFalse);
    expect(PageTransitionCache.isWarmedFor(CodexThemeMode.light), isFalse);
    expect(PageTransitionCache.isWarmedFor(CodexThemeMode.papyrus), isFalse);

    // Repeated clear is safe and idempotent.
    PageTransitionCache.clear();
  });
}
