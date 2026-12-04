import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';
import '../models/lore_entry.dart';
import 'codex_ambient_shell.dart';
import 'codex_components.dart';

enum CodexTourType { reader, author }

enum CodexTourAction {
  openedArtifacts,
  openedStory,
  finishedReading,
  votedStory,
  selectedVaultTab,
  selectedSanctumTab,
  selectedAboutTab,
  selectedTranscribeTab,
  openedStudio,
}

class CodexTourStep {
  const CodexTourStep({
    required this.badge,
    required this.icon,
    required this.title,
    required this.description,
    required this.actionHint,
    required this.primaryLabel,
    this.targetKey,
    this.advanceOnAction,
    this.demonstrateAction,
    this.onAdvance,
    this.onEnter,
  });

  final String badge;
  final IconData icon;
  final String title;
  final String description;
  final String actionHint;
  final String primaryLabel;
  final GlobalKey? Function(CodexTourController ctrl)? targetKey;
  final CodexTourAction? advanceOnAction;
  final void Function(CodexTourController ctrl)? demonstrateAction;
  final void Function(CodexTourController ctrl)? onAdvance;
  final void Function(CodexTourController ctrl)? onEnter;
}

class CodexTourState {
  const CodexTourState({
    required this.type,
    required this.stepIndex,
    required this.steps,
  });

  final CodexTourType type;
  final int stepIndex;
  final List<CodexTourStep> steps;

  CodexTourStep get currentStep => steps[stepIndex];
  bool get isFirst => stepIndex == 0;
  bool get isLast => stepIndex >= steps.length - 1;
}

/// Manages interactive spotlight walkthroughs and cross-screen target keys.
class CodexTourController extends ChangeNotifier {
  final List<GlobalKey> navTabKeys = List.generate(5, (_) => GlobalKey());
  final GlobalKey artifactsPortalCardKey = GlobalKey();
  final GlobalKey artifactsSearchBarKey = GlobalKey();
  final GlobalKey firstArtifactCardKey = GlobalKey();
  final GlobalKey readerStoryBodyKey = GlobalKey();
  final GlobalKey readerVoteBarKey = GlobalKey();
  final GlobalKey aboutUsHierarchyKey = GlobalKey();
  final GlobalKey transcribeFilterRowKey = GlobalKey();
  final GlobalKey transcribeNewButtonKey = GlobalKey();
  final GlobalKey studioDivisionChipsKey = GlobalKey();
  final GlobalKey studioStoryToolsKey = GlobalKey();
  final GlobalKey studioBackdropKey = GlobalKey();
  final GlobalKey studioSubmitActionsKey = GlobalKey();

  ValueChanged<int>? onSelectRootTab;
  VoidCallback? onPopArchiveToHub;
  ValueChanged<ArchiveDivision>? onOpenArchiveDivision;
  bool Function()? onOpenFirstArtifact;
  VoidCallback? onScrollReaderToEnd;
  VoidCallback? onPopReaderIfOpen;
  VoidCallback? onOpenTranscribeStudio;
  Future<void> Function(CodexTourType type)? onTourCompleted;

  CodexTourState? _activeTour;
  CodexTourState? get activeTour => _activeTour;
  bool get isActive => _activeTour != null;
  bool isWaitingFor(CodexTourAction action) =>
      _activeTour?.currentStep.advanceOnAction == action;

  static final List<CodexTourStep> _readerSteps = [
    CodexTourStep(
      badge: '01 · GRAND ARCHIVE',
      icon: Icons.explore_outlined,
      title: 'Choose an Archive Division',
      description:
          'The Grand Archive is split into four divisions: Artifacts, Realm, '
          'Group of Interest, and Entities.',
      actionHint:
          'Tap the glowing Artifacts portal above—or press Open Artifacts—to step inside.',
      primaryLabel: 'Open Artifacts',
      targetKey: (c) => c.artifactsPortalCardKey,
      advanceOnAction: CodexTourAction.openedArtifacts,
      demonstrateAction: (c) {
        c.onSelectRootTab?.call(0);
        c.onOpenArchiveDivision?.call(ArchiveDivision.artifacts);
      },
    ),
    CodexTourStep(
      badge: '02 · SEARCH & FILTER',
      icon: Icons.manage_search_outlined,
      title: 'Search & Filter Entries',
      description:
          'Find anomalies by title, [0001] code, Anomaly Class, or Era using '
          'the search bar and filter pills.',
      actionHint:
          'Try filtering entries here, then press Next to pick a story to read.',
      primaryLabel: 'Next',
      targetKey: (c) => c.artifactsSearchBarKey,
    ),
    CodexTourStep(
      badge: '03 · OPEN A STORY',
      icon: Icons.menu_book_outlined,
      title: 'Tap a Story to Read',
      description:
          'Tap any catalogued story card to read its chapters. After finishing '
          'a story, you can vote and critique its quality for the community!',
      actionHint:
          'Tap the highlighted story card—or press Open Story below—to begin reading.',
      primaryLabel: 'Open Story',
      targetKey: (c) => c.firstArtifactCardKey,
      advanceOnAction: CodexTourAction.openedStory,
    ),
    CodexTourStep(
      badge: '04 · FINISH READING',
      icon: Icons.chrome_reader_mode_outlined,
      title: 'Read Through the Entry',
      description:
          'Read the full dossier from top to bottom (+2 TP on open, +4 TP on '
          'completion), then head down to the end of the chapter.',
      actionHint:
          'Scroll down when finished—or press Jump to Vote—to rate and critique this entry.',
      primaryLabel: 'Jump to Vote',
      targetKey: (c) => c.readerStoryBodyKey,
      advanceOnAction: CodexTourAction.finishedReading,
      demonstrateAction: (c) => c.onScrollReaderToEnd?.call(),
    ),
    CodexTourStep(
      badge: '05 · VOTE & CRITIQUE',
      icon: Icons.thumbs_up_down_outlined,
      title: 'Vote & Critique This Story',
      description:
          'Help the community judge if an entry is good or needs improvement! '
          'Tap ▲ to endorse quality writing or ▼ to critique weak entries (+2 TP); '
          'low-rated entries are flagged for Council review.',
      actionHint:
          'Tap ▲ or ▼ in the highlighted bar—or press Continue Tour when done.',
      primaryLabel: 'Continue Tour',
      targetKey: (c) => c.readerVoteBarKey,
      advanceOnAction: CodexTourAction.votedStory,
      onEnter: (c) => c.onScrollReaderToEnd?.call(),
      onAdvance: (c) {
        c.onPopReaderIfOpen?.call();
        c.onSelectRootTab?.call(1);
      },
    ),
    CodexTourStep(
      badge: '06 · PERSONAL VAULT',
      icon: Icons.bookmarks_outlined,
      title: 'Save Favorites to Vault',
      description:
          'Bookmark artifacts and dossiers while reading so you can reopen '
          'them immediately from your Vault tab.',
      actionHint:
          'Tap the highlighted Vault tab—or press Open Vault—to inspect it.',
      primaryLabel: 'Open Vault',
      targetKey: (c) => c.navTabKeys[1],
      advanceOnAction: CodexTourAction.selectedVaultTab,
      demonstrateAction: (c) => c.onSelectRootTab?.call(1),
    ),
    CodexTourStep(
      badge: '07 · SANCTUM & SETTINGS',
      icon: Icons.tune_outlined,
      title: 'Customize Reader & Guides',
      description:
          'Sanctum holds your rank standing, Truth Points, font size, paper '
          'backdrop, Safe Motion / Performance toggles, and replayable guides.',
      actionHint:
          'Tap the highlighted Sanctum tab—or press Open Sanctum—to view it.',
      primaryLabel: 'Open Sanctum',
      targetKey: (c) => c.navTabKeys[3],
      advanceOnAction: CodexTourAction.selectedSanctumTab,
      demonstrateAction: (c) => c.onSelectRootTab?.call(3),
    ),
    CodexTourStep(
      badge: '08 · ABOUT US & ORDER',
      icon: Icons.auto_stories_outlined,
      title: 'Discover the Codex Order',
      description:
          'Visit About Us anytime to read our Archive history, mission, and '
          'the 10 Arcane Tarot ranks of Keepers and Overseers.',
      actionHint:
          'Tap the highlighted About Us tab—or press Open About Us—to step inside.',
      primaryLabel: 'Open About Us',
      targetKey: (c) => c.navTabKeys[4],
      advanceOnAction: CodexTourAction.selectedAboutTab,
      demonstrateAction: (c) => c.onSelectRootTab?.call(4),
    ),
    CodexTourStep(
      badge: '09 · TAROT HIERARCHY',
      icon: Icons.style_outlined,
      title: 'Explore Tarot Ranks & Callings',
      description:
          'Browse Levels 1–5 below and tap any tarot card to view its lore and '
          'Keepers roster. At Levels 2 & 3, you can seal your permanent Calling here!',
      actionHint:
          'Scroll through the Tarot cards below, then tap Next to finish the tour.',
      primaryLabel: 'Next',
      targetKey: (c) => c.aboutUsHierarchyKey,
    ),
    CodexTourStep(
      badge: '10 · LEVEL 2 UNLOCK',
      icon: Icons.auto_awesome_outlined,
      title: 'Earn Truth Points for Authorship',
      description:
          'Open stories (+2 TP), complete reads (+4 TP), and vote (+2 TP). At '
          '25 Truth Points (Level 2), Clairvoyance Studio unlocks here so you '
          'can compose entries!',
      actionHint: 'Return to the Archive ready to explore your first entry.',
      primaryLabel: 'Finish Tour',
      targetKey: (c) => c.navTabKeys[2],
      demonstrateAction: (c) {
        c.onSelectRootTab?.call(0);
        c.onPopArchiveToHub?.call();
      },
    ),
  ];

  static final List<CodexTourStep> _authorSteps = [
    CodexTourStep(
      badge: '01 · LEVEL 2 UNLOCKED',
      icon: Icons.edit_note_outlined,
      title: 'Enter Clairvoyance Studio',
      description:
          'You reached Level 2 standing! Use the Transcribe tab to compose '
          'new Artifacts or Lore Division entries.',
      actionHint:
          'Tap the highlighted Transcribe tab—or press Open Transcribe—to enter.',
      primaryLabel: 'Open Transcribe',
      targetKey: (c) => c.navTabKeys[2],
      advanceOnAction: CodexTourAction.selectedTranscribeTab,
      demonstrateAction: (c) => c.onSelectRootTab?.call(2),
    ),
    CodexTourStep(
      badge: '02 · QUEUE FILTERS',
      icon: Icons.filter_list_outlined,
      title: 'Manage Drafts & Submissions',
      description:
          'Switch between All, Drafts, Pending, and Approved entries. Private '
          'drafts stay saved locally or in your account until submitted.',
      actionHint: 'Filter your studio queue here, then tap Next to create one.',
      primaryLabel: 'Next',
      targetKey: (c) => c.transcribeFilterRowKey,
    ),
    CodexTourStep(
      badge: '03 · CREATE AN ENTRY',
      icon: Icons.add_circle_outline,
      title: 'Launch the Entry Studio',
      description:
          'Start drafting anytime from Clairvoyance Studio. Submitting a '
          'completed dossier awards +5 Truth Points.',
      actionHint:
          'Tap the highlighted ＋ New button—or press Open Studio—to follow along.',
      primaryLabel: 'Open Studio',
      targetKey: (c) => c.transcribeNewButtonKey,
      advanceOnAction: CodexTourAction.openedStudio,
      demonstrateAction: (c) => c.onOpenTranscribeStudio?.call(),
    ),
    CodexTourStep(
      badge: '04 · DIVISION & IDENTITY',
      icon: Icons.category_outlined,
      title: 'Choose Division, Class & Era',
      description:
          'Select Artifacts or a Lore Division above (Realm, Group of Interest, '
          'or Entities), then set your entry title, preset or custom Anomaly '
          'Class, and Era / Origin.',
      actionHint:
          'Switch divisions anytime here, or tap Next to inspect the writing tools.',
      primaryLabel: 'Next',
      targetKey: (c) => c.studioDivisionChipsKey,
    ),
    CodexTourStep(
      badge: '05 · STORYTELLING TOOLS',
      icon: Icons.auto_fix_high_outlined,
      title: 'Arcane Ink, Classify & Reorder Tools',
      description:
          'Format prose with ✦ Style & Effects (fonts, colors, animated effects '
          '& [[Entry]] links), hide secrets with 🔒 Classify, or use Preview '
          'Ink, ⤢ Fullscreen, ✎ Rename, and ↑ / ↓ reorder.',
      actionHint:
          'Try any formatting tool above, then tap Next for visuals & backdrops.',
      primaryLabel: 'Next',
      targetKey: (c) => c.studioStoryToolsKey,
    ),
    CodexTourStep(
      badge: '06 · ARTWORK & ATMOSPHERE',
      icon: Icons.palette_outlined,
      title: 'Relic Art, Backdrops & Memorandums',
      description:
          'Attach & crop Relic illustrations (static PNG or animated GIF), '
          'customize your story’s Reader Backdrop here, and append Memorandums '
          'below for agent reports or epilogues.',
      actionHint:
          'Customize your reading chamber ambiance, then tap Next to finish.',
      primaryLabel: 'Next',
      targetKey: (c) => c.studioBackdropKey,
    ),
    CodexTourStep(
      badge: '07 · SAVE OR SUBMIT',
      icon: Icons.verified_outlined,
      title: 'Save Drafts or Submit for Council',
      description:
          'Save progress privately with Save draft anytime, or tap Submit for '
          'review when ready for Archival Council approval (+5 TP).',
      actionHint:
          'You are all set—tap Start Writing to dismiss this guide and create!',
      primaryLabel: 'Start Writing',
      targetKey: (c) => c.studioSubmitActionsKey,
    ),
  ];

  void startReaderTour() {
    onPopReaderIfOpen?.call();
    onSelectRootTab?.call(0);
    onPopArchiveToHub?.call();
    _activeTour = CodexTourState(
      type: CodexTourType.reader,
      stepIndex: 0,
      steps: _readerSteps,
    );
    notifyListeners();
  }

  void startAuthorTour({bool startInsideTranscribe = false}) {
    onPopReaderIfOpen?.call();
    final initialIndex = startInsideTranscribe ? 1 : 0;
    if (startInsideTranscribe) {
      onSelectRootTab?.call(2);
    }
    _activeTour = CodexTourState(
      type: CodexTourType.author,
      stepIndex: initialIndex,
      steps: _authorSteps,
    );
    notifyListeners();
  }

  void notifyAction(CodexTourAction action) {
    final tour = _activeTour;
    if (tour == null) return;
    if (tour.currentStep.advanceOnAction != action) return;
    _advanceStep(runDemonstrate: false);
  }

  void nextOrDemonstrate() {
    final tour = _activeTour;
    if (tour == null) return;
    if (tour.currentStep.advanceOnAction == CodexTourAction.openedStory) {
      final opened = onOpenFirstArtifact?.call() ?? false;
      if (!opened) {
        // Empty archive or guest user: skip ReaderScreen-only steps cleanly.
        _jumpToStep(tour, 5);
        return;
      }
      _advanceStep(runDemonstrate: false);
      return;
    }
    _advanceStep(runDemonstrate: true);
  }

  void _jumpToStep(CodexTourState tour, int nextIndex) {
    _activeTour = CodexTourState(
      type: tour.type,
      stepIndex: nextIndex.clamp(0, tour.steps.length - 1),
      steps: tour.steps,
    );
    _activeTour?.currentStep.onEnter?.call(this);
    notifyListeners();
  }

  void previousStep() {
    final tour = _activeTour;
    if (tour == null || tour.isFirst) return;
    final prevIndex = tour.stepIndex - 1;
    // Ensure root state matches previous step cleanly
    if (tour.type == CodexTourType.reader) {
      if (prevIndex == 0) {
        onPopReaderIfOpen?.call();
        onSelectRootTab?.call(0);
        onPopArchiveToHub?.call();
      } else if (prevIndex == 1 || prevIndex == 2) {
        onPopReaderIfOpen?.call();
        onSelectRootTab?.call(0);
      } else if (prevIndex == 5) {
        onSelectRootTab?.call(1);
      } else if (prevIndex == 6 || prevIndex == 7) {
        onSelectRootTab?.call(3);
      } else if (prevIndex == 8) {
        onSelectRootTab?.call(4);
      }
    } else if (tour.type == CodexTourType.author) {
      if (prevIndex <= 2) {
        onSelectRootTab?.call(2);
      }
    }
    _activeTour = CodexTourState(
      type: tour.type,
      stepIndex: prevIndex,
      steps: tour.steps,
    );
    _activeTour?.currentStep.onEnter?.call(this);
    notifyListeners();
  }

  void dismissTour() {
    final tour = _activeTour;
    if (tour == null) return;
    _activeTour = null;
    notifyListeners();
    onTourCompleted?.call(tour.type);
  }

  void _advanceStep({required bool runDemonstrate}) {
    final tour = _activeTour;
    if (tour == null) return;
    final step = tour.currentStep;
    step.onAdvance?.call(this);
    if (runDemonstrate) {
      step.demonstrateAction?.call(this);
    }
    if (tour.isLast) {
      _activeTour = null;
      notifyListeners();
      onTourCompleted?.call(tour.type);
      return;
    }
    _activeTour = CodexTourState(
      type: tour.type,
      stepIndex: tour.stepIndex + 1,
      steps: tour.steps,
    );
    _activeTour?.currentStep.onEnter?.call(this);
    notifyListeners();
  }
}

final codexTourProvider = ChangeNotifierProvider<CodexTourController>(
  (ref) => CodexTourController(),
);

/// Full-screen spotlight coach-mark overlay rendered above the Navigator so
/// users can tap highlighted UI controls directly across screens.
class CodexInteractiveTourOverlay extends ConsumerStatefulWidget {
  const CodexInteractiveTourOverlay({super.key});

  @override
  ConsumerState<CodexInteractiveTourOverlay> createState() =>
      _CodexInteractiveTourOverlayState();
}

class _CodexInteractiveTourOverlayState
    extends ConsumerState<CodexInteractiveTourOverlay>
    with WidgetsBindingObserver {
  Rect? _targetRect;
  Timer? _trackTimer;
  int _trackTicks = 0;
  CodexTourType? _lastType;
  int? _lastStepIndex;
  int? _ensuredStepIndex;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _trackTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    final tour = ref.read(codexTourProvider).activeTour;
    if (tour != null) {
      _scheduleTargetMeasurement(tour);
    }
  }

  void _scheduleTargetMeasurement(CodexTourState? tour) {
    _trackTimer?.cancel();
    if (tour == null) {
      if (_targetRect != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _targetRect = null);
        });
      }
      return;
    }
    _trackTicks = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureTarget(tour);
      // Track route/tab slide settling over a bounded window (~540ms).
      _trackTimer = Timer.periodic(const Duration(milliseconds: 30), (t) {
        if (!mounted || _trackTicks >= 18) {
          t.cancel();
          return;
        }
        _trackTicks++;
        _measureTarget(ref.read(codexTourProvider).activeTour);
      });
    });
  }

  void _measureTarget(CodexTourState? tour) {
    if (!mounted || tour == null) return;
    final ctrl = ref.read(codexTourProvider);
    final key = tour.currentStep.targetKey?.call(ctrl);
    final targetCtx = key?.currentContext;
    if (targetCtx == null || !targetCtx.mounted) {
      if (_targetRect != null) {
        setState(() => _targetRect = null);
      }
      return;
    }
    final targetRender = targetCtx.findRenderObject();
    final overlayRender = context.findRenderObject();
    if (targetRender is! RenderBox ||
        overlayRender is! RenderBox ||
        !targetRender.hasSize ||
        !overlayRender.hasSize) {
      return;
    }

    final topLeft = targetRender.localToGlobal(
      Offset.zero,
      ancestor: overlayRender,
    );
    final rawRect = topLeft & targetRender.size;
    final inflated = rawRect.inflate(6);
    final screenRect = Offset.zero & overlayRender.size;
    final viewPadding = MediaQuery.paddingOf(context);
    final clipped =
        !inflated.overlaps(screenRect) ||
        (inflated.height <= screenRect.height - 120 &&
            (inflated.top < viewPadding.top + 8 ||
                inflated.bottom > screenRect.height - viewPadding.bottom - 8));
    if (clipped && _ensuredStepIndex != tour.stepIndex) {
      _ensuredStepIndex = tour.stepIndex;
      Scrollable.ensureVisible(
        targetCtx,
        alignment: 0.12,
        duration: Duration.zero,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _measureTarget(ref.read(codexTourProvider).activeTour);
      });
      return;
    }
    final clamped = Rect.fromLTRB(
      inflated.left.clamp(0.0, screenRect.width),
      inflated.top.clamp(0.0, screenRect.height),
      inflated.right.clamp(0.0, screenRect.width),
      inflated.bottom.clamp(0.0, screenRect.height),
    );
    if (_targetRect != clamped) {
      setState(() => _targetRect = clamped);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = ref.watch(codexTourProvider);
    final tour = ctrl.activeTour;

    if (tour?.type != _lastType || tour?.stepIndex != _lastStepIndex) {
      _lastType = tour?.type;
      _lastStepIndex = tour?.stepIndex;
      _ensuredStepIndex = null;
      _scheduleTargetMeasurement(tour);
    }

    if (tour == null) {
      return const SizedBox.shrink();
    }

    final p = context.codex;
    final perfMode = CodexRenderModeScope.isPerformanceMode(context);
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final rect = _targetRect;
    final step = tour.currentStep;

    final spaceAbove = rect == null
        ? 0.0
        : (rect.top - padding.top - 12).clamp(0.0, size.height);
    final spaceBelow = rect == null
        ? size.height
        : (size.height - padding.bottom - rect.bottom - 12)
              .clamp(0.0, size.height);
    final maxVerticalSpace =
        spaceAbove > spaceBelow ? spaceAbove : spaceBelow;
    final canPlaceBesideRight =
        rect != null &&
        maxVerticalSpace < 340 &&
        (size.width - padding.right - rect.right - 24) >= 320;
    final canPlaceBesideLeft =
        rect != null &&
        !canPlaceBesideRight &&
        maxVerticalSpace < 340 &&
        (rect.left - padding.left - 24) >= 320;
    final placeBelow = rect == null || spaceBelow >= spaceAbove;
    final availableCardHeight = (canPlaceBesideRight || canPlaceBesideLeft)
        ? size.height - padding.vertical - 24
        : (rect == null
              ? size.height - padding.vertical - 32
              : (placeBelow ? spaceBelow : spaceAbove)
                    .clamp(120.0, size.height));

    return Positioned.fill(
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            // Visual darkened scrim with cutout window (non-hit-testing).
            IgnorePointer(
              child: CustomPaint(
                size: Size.infinite,
                painter: _SpotlightScrimPainter(
                  targetRect: rect,
                  scrimColor: Colors.black.withValues(alpha: 0.68),
                  accentColor: p.accent,
                  showGlow: !perfMode,
                ),
              ),
            ),
            // Hit blockers around the cutout so ONLY the spotlighted widget + coach card take taps.
            if (rect != null) ...[
              if (rect.top > 0)
                Positioned(
                  left: 0,
                  top: 0,
                  right: 0,
                  height: rect.top,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: const SizedBox.expand(),
                  ),
                ),
              if (rect.bottom < size.height)
                Positioned(
                  left: 0,
                  top: rect.bottom,
                  right: 0,
                  bottom: 0,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: const SizedBox.expand(),
                  ),
                ),
              if (rect.left > 0)
                Positioned(
                  left: 0,
                  top: rect.top,
                  width: rect.left,
                  height: rect.height,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: const SizedBox.expand(),
                  ),
                ),
              if (rect.right < size.width)
                Positioned(
                  left: rect.right,
                  top: rect.top,
                  right: 0,
                  height: rect.height,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: const SizedBox.expand(),
                  ),
                ),
            ] else
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: const SizedBox.expand(),
                ),
              ),
            // Coach card anchored strictly outside the spotlight rect so it never obscures the target.
            Positioned(
              left: canPlaceBesideRight
                  ? rect.right + 16
                  : padding.left + 16,
              right: canPlaceBesideLeft
                  ? (size.width - rect.left) + 16
                  : padding.right + 16,
              top: (canPlaceBesideRight || canPlaceBesideLeft || rect == null)
                  ? padding.top + 14
                  : (placeBelow ? rect.bottom + 12 : padding.top + 12),
              bottom:
                  (canPlaceBesideRight || canPlaceBesideLeft || rect == null)
                  ? padding.bottom + 14
                  : (placeBelow
                        ? padding.bottom + 12
                        : (size.height - rect.top) + 12),
              child: Align(
                alignment: (canPlaceBesideRight ||
                        canPlaceBesideLeft ||
                        rect == null)
                    ? Alignment.center
                    : (placeBelow
                          ? Alignment.topCenter
                          : Alignment.bottomCenter),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 460,
                    maxHeight: availableCardHeight,
                  ),
                  child: CodexSectionCard(
                    showGlow: !perfMode,
                    borderColor: p.accent.withValues(alpha: 0.55),
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(step.icon, size: 17, color: p.accent),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${tour.type == CodexTourType.reader ? 'READER TOUR' : 'AUTHOR TOUR'} · ${step.badge}',
                                  style: CodexTypography.dossierLabel(
                                    p.accent,
                                    active: true,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: ctrl.dismissTour,
                                style: TextButton.styleFrom(
                                  foregroundColor: p.textMuted,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('Skip'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            step.title,
                            style: CodexTypography.cardTitle(p.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            step.description,
                            style: CodexTypography.body(
                              p.textPrimary.withValues(alpha: 0.9),
                            ).copyWith(height: 1.32),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: p.accent.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: p.accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.touch_app_outlined,
                                  size: 16,
                                  color: p.accent,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    step.actionHint,
                                    style: CodexTypography.metadata(
                                      p.textPrimary,
                                    ).copyWith(height: 1.28),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < tour.steps.length; i++)
                                Container(
                                  width: i == tour.stepIndex ? 18 : 6,
                                  height: 6,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: i == tour.stepIndex
                                        ? p.accent
                                        : p.textMuted.withValues(alpha: 0.32),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (!tour.isFirst) ...[
                                Expanded(
                                  child: CodexButton(
                                    label: 'Back',
                                    filled: false,
                                    mutedOutline: true,
                                    onTap: ctrl.previousStep,
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                flex: 2,
                                child: CodexButton(
                                  label: step.primaryLabel,
                                  onTap: ctrl.nextOrDemonstrate,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  const _SpotlightScrimPainter({
    required this.targetRect,
    required this.scrimColor,
    required this.accentColor,
    required this.showGlow,
  });

  final Rect? targetRect;
  final Color scrimColor;
  final Color accentColor;
  final bool showGlow;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final rect = targetRect;
    if (rect == null) {
      canvas.drawPath(full, Paint()..color = scrimColor);
      return;
    }

    final cutout = RRect.fromRectAndRadius(rect, const Radius.circular(14));
    final hole = Path()..addRRect(cutout);
    final overlayPath = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(overlayPath, Paint()..color = scrimColor);

    if (showGlow) {
      canvas.drawRRect(
        cutout,
        Paint()
          ..color = accentColor.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }

    canvas.drawRRect(
      cutout,
      Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter old) =>
      old.targetRect != targetRect ||
      old.scrimColor != scrimColor ||
      old.accentColor != accentColor ||
      old.showGlow != showGlow;
}
