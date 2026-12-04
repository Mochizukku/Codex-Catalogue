import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/startup/codex_preloader.dart';
import 'core/theme/codex_theme.dart';
import 'core/theme/codex_tokens.dart';
import 'features/about/about_us_screen.dart';
import 'features/archive/archive_screen.dart';
import 'features/auth/auth_screen.dart';
import 'features/landing/landing_screen.dart';
import 'features/sanctum/sanctum_screen.dart';
import 'features/transcribe/transcribe_screen.dart';
import 'features/vault/vault_screen.dart';
import 'firebase_options.dart';
import 'models/app_user.dart';
import 'providers/codex_providers.dart';
import 'widgets/codex_ambient_shell.dart';
import 'widgets/codex_components.dart';
import 'widgets/codex_page_transition.dart';
import 'widgets/codex_tutorial_dialog.dart';
import 'widgets/codex_update_prompt.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
  }
  runApp(
    ProviderScope(
      overrides: [firebaseReadyProvider.overrideWith((ref) => firebaseReady)],
      child: const CodexCatalogueApp(),
    ),
  );
}

class CodexCatalogueApp extends ConsumerWidget {
  const CodexCatalogueApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(globalThemeModeProvider);
    final safeMode = ref.watch(photosensitiveSafeModeProvider);
    final perfMode = ref.watch(performanceModeProvider);
    return MaterialApp(
      title: 'Codex Catalogue',
      debugShowCheckedModeBanner: false,
      theme: CodexTheme.build(mode),
      builder: (context, child) => CodexRenderModeScope(
        safeMode: safeMode,
        performanceMode: perfMode,
        child: Stack(
          children: [
            child ?? const SizedBox.shrink(),
            const CodexInteractiveTourOverlay(),
          ],
        ),
      ),
      home: const CodexRootGate(),
    );
  }
}

class CodexRootGate extends ConsumerStatefulWidget {
  const CodexRootGate({super.key});

  @override
  ConsumerState<CodexRootGate> createState() => _CodexRootGateState();
}

class _CodexRootGateState extends ConsumerState<CodexRootGate>
    with WidgetsBindingObserver {
  static const _tabs = [
    (glyph: '▤', label: 'Archive'),
    (glyph: '⇩', label: 'Vault'),
    (glyph: '✎', label: 'Transcribe'),
    (glyph: '☥', label: 'Sanctum'),
    (glyph: '✦', label: 'About Us'),
  ];

  bool _startupReady = false;
  bool _preloadStarted = false;
  double _preloadProgress = 0.0;
  String _preloadLabel = 'Awakening Codex Catalogue...';
  bool _showLanding = true;
  int _tabIndex = 0;
  bool _authRouteOpen = false;
  bool _tutorialSchedulePending = false;
  bool _updateCheckStarted = false;
  bool _updateDialogScheduled = false;
  bool _updateDialogShown = false;
  late final CodexTourController _tour;

  final _archiveTabKey = GlobalKey();
  final _transcribeTabKey = GlobalKey();

  void _selectRootTabForTour(int i) {
    if (mounted) setState(() => _tabIndex = i);
  }

  void _popToRootForTour() {
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
  }

  Future<void> _handleTourCompleted(CodexTourType type) async {
    if (!mounted) return;
    switch (type) {
      case CodexTourType.reader:
        await CodexTutorialPrefs.markReaderSeen(ref);
        if (mounted) _schedulePostReaderAuthorCheck();
      case CodexTourType.author:
        final current = ref.read(currentUserProvider).valueOrNull;
        await CodexTutorialPrefs.markAuthorSeen(ref, uid: current?.uid);
    }
  }

  late final List<Widget> _tabScreens = [
    ArchiveScreen(
      key: _archiveTabKey,
      onShowLanding: () => setState(() => _showLanding = true),
    ),
    VaultScreen(onBrowseArchive: () => setState(() => _tabIndex = 0)),
    TranscribeScreen(key: _transcribeTabKey),
    SanctumScreen(
      onShowLanding: () => setState(() => _showLanding = true),
      onSignedOut: () {
        setState(() {
          _showLanding = true;
          _tabIndex = 0;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openAuth(false);
        });
      },
    ),
    const AboutUsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tour = ref.read(codexTourProvider);
    _tour.onSelectRootTab = _selectRootTabForTour;
    _tour.onPopReaderIfOpen = _popToRootForTour;
    _tour.onTourCompleted = _handleTourCompleted;
  }

  @override
  void dispose() {
    if (_tour.onSelectRootTab == _selectRootTabForTour) {
      _tour.onSelectRootTab = null;
    }
    if (_tour.onPopReaderIfOpen == _popToRootForTour) {
      _tour.onPopReaderIfOpen = null;
    }
    if (_tour.onTourCompleted == _handleTourCompleted) {
      _tour.onTourCompleted = null;
    }
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    super.didHaveMemoryPressure();
    CodexPreloader.clearAnimationCaches();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_preloadStarted) return;
    _preloadStarted = true;
    _runStartupPreload();
  }

  @override
  void reassemble() {
    super.reassemble();
    CodexPreloader.clearAnimationCaches();
  }

  Future<void> _runStartupPreload() async {
    await CodexPreloader.run(
      context,
      ref,
      onProgress: (progress, label) {
        if (!mounted) return;
        setState(() {
          _preloadProgress = progress;
          _preloadLabel = label;
        });
      },
    );
    if (!mounted) return;
    setState(() => _startupReady = true);
  }

  void _openAuth(bool signUp) {
    if (_authRouteOpen) return;
    _authRouteOpen = true;
    Navigator.of(context)
        .push(
          buildCodexSlideRoute<void>(
            AuthScreen(
              initialSignUp: signUp,
              onSuccess: () {
                Navigator.of(context).pop();
                setState(() => _showLanding = false);
              },
            ),
            duration: const Duration(milliseconds: 220),
            reverseDuration: const Duration(milliseconds: 80),
          ),
        )
        .whenComplete(() {
          if (mounted) {
            setState(() => _authRouteOpen = false);
          } else {
            _authRouteOpen = false;
          }
        });
  }

  void _handleSelectTab(int index) {
    setState(() => _tabIndex = index);
    final tour = ref.read(codexTourProvider);
    switch (index) {
      case 1:
        tour.notifyAction(CodexTourAction.selectedVaultTab);
      case 2:
        tour.notifyAction(CodexTourAction.selectedTranscribeTab);
      case 3:
        tour.notifyAction(CodexTourAction.selectedSanctumTab);
      case 4:
        tour.notifyAction(CodexTourAction.selectedAboutTab);
    }
  }

  void _maybeScheduleTutorial({
    required bool readerSeen,
    required bool authorSeen,
    required bool authorReady,
    required AppUser? user,
  }) {
    final tour = ref.read(codexTourProvider);
    if (tour.isActive || _tutorialSchedulePending) return;
    if (!readerSeen) {
      _tutorialSchedulePending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _tutorialSchedulePending = false;
        if (!mounted) return;
        final currentTour = ref.read(codexTourProvider);
        if (currentTour.isActive || ref.read(readerTutorialSeenProvider)) {
          return;
        }
        currentTour.startReaderTour();
      });
      return;
    }

    if (user != null && user.canCreateLogs && authorReady && !authorSeen) {
      _tutorialSchedulePending = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _tutorialSchedulePending = false;
        if (!mounted) return;
        final currentTour = ref.read(codexTourProvider);
        final current = ref.read(currentUserProvider).valueOrNull;
        if (currentTour.isActive ||
            current == null ||
            !current.canCreateLogs ||
            ref.read(authorTutorialSeenProvider)) {
          return;
        }
        currentTour.startAuthorTour();
      });
    }
  }

  void _schedulePostReaderAuthorCheck() {
    final user = ref.read(currentUserProvider).valueOrNull;
    final authorSeen = ref.read(authorTutorialSeenProvider);
    final syncedUid = ref.read(authorTutorialSyncedUidProvider);
    final authorReady =
        CodexTutorialPrefs.isTestBinding ||
        (user != null && syncedUid == user.uid);
    if (user != null && user.canCreateLogs && authorReady && !authorSeen) {
      _maybeScheduleTutorial(
        readerSeen: true,
        authorSeen: authorSeen,
        authorReady: authorReady,
        user: user,
      );
    }
  }

  void _maybeScheduleUpdateCheckAndPrompt(BuildContext context) {
    if (!_updateCheckStarted && ref.read(codexAutoUpdateEnabledProvider)) {
      _updateCheckStarted = true;
      Future.microtask(
        () => ref.read(codexAppUpdateProvider.notifier).checkForUpdate(),
      );
    }

    final updateState = ref.watch(codexAppUpdateProvider);
    if (!updateState.shouldShowFrontPrompt ||
        _updateDialogShown ||
        _updateDialogScheduled ||
        _authRouteOpen ||
        ref.read(codexTourProvider).isActive) {
      return;
    }

    _updateDialogScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _updateDialogScheduled = false;
      if (!mounted ||
          _updateDialogShown ||
          _authRouteOpen ||
          ref.read(codexTourProvider).isActive) {
        return;
      }
      if (!ref.read(codexAppUpdateProvider).shouldShowFrontPrompt) return;
      _updateDialogShown = true;
      showCodexAppUpdateDialog(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_startupReady) {
      return _StartupPreloadVeil(
        progress: _preloadProgress,
        label: _preloadLabel,
      );
    }

    final warningAcknowledged = ref.watch(
      photosensitiveWarningAcknowledgedProvider,
    );
    if (!warningAcknowledged) {
      final perfMode = ref.watch(performanceModeProvider);
      return _PhotosensitiveWarningGate(
        performanceMode: perfMode,
        onTogglePerformance: (next) =>
            CodexAccessibilityPrefs.setPerformanceMode(ref, next),
        onEnableSafeMode: () => CodexAccessibilityPrefs.acknowledgeWarning(
          ref,
          enableSafeMode: true,
        ),
        onContinueStandard: () => CodexAccessibilityPrefs.acknowledgeWarning(
          ref,
          enableSafeMode: false,
        ),
      );
    }

    _maybeScheduleUpdateCheckAndPrompt(context);

    final userAsync = ref.watch(currentUserProvider);
    final user = userAsync.hasError ? null : userAsync.valueOrNull;

    if (user == null && _showLanding) {
      return LandingScreen(
        onEnterArchive: () => setState(() {
          _showLanding = false;
          _tabIndex = 0;
        }),
        onSignUp: () => _openAuth(true),
        onSignIn: () => _openAuth(false),
      );
    }

    final p = context.codex;
    final pendingCouncilCount = ref.watch(totalPendingCouncilCountProvider);
    final aboutBadgeCount = (user?.hasPendingBranchChoice ?? false) ? 1 : 0;

    final readerSeen = ref.watch(readerTutorialSeenProvider);
    final authorSeen = ref.watch(authorTutorialSeenProvider);
    final syncedAuthorUid = ref.watch(authorTutorialSyncedUidProvider);
    if (!CodexTutorialPrefs.isTestBinding && user?.uid != syncedAuthorUid) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          CodexTutorialPrefs.syncAuthorForUser(ref, user?.uid);
        }
      });
    }
    final authorReady =
        CodexTutorialPrefs.isTestBinding ||
        (user != null && syncedAuthorUid == user.uid);
    if (!_authRouteOpen) {
      _maybeScheduleTutorial(
        readerSeen: readerSeen,
        authorSeen: authorSeen,
        authorReady: authorReady,
        user: user,
      );
    }

    final tour = ref.read(codexTourProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        final content = SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 940),
              child: _SlidingTabViewport(
                activeIndex: _tabIndex,
                children: _tabScreens,
              ),
            ),
          ),
        );

        return Scaffold(
          backgroundColor: p.background,
          body: CodexAmbientBackground(
            child: isWide
                ? Row(
                    children: [
                      _ArcaneNavRail(
                        tabs: _tabs,
                        tabKeys: tour.navTabKeys,
                        activeIndex: _tabIndex,
                        user: user,
                        sanctumBadgeCount: pendingCouncilCount,
                        aboutBadgeCount: aboutBadgeCount,
                        onSelect: _handleSelectTab,
                        onLogoTap: () => setState(() => _showLanding = true),
                      ),
                      Expanded(child: content),
                    ],
                  )
                : content,
          ),
          bottomNavigationBar: isWide
              ? null
              : _ArcaneBottomNavBar(
                  tabs: _tabs,
                  tabKeys: tour.navTabKeys,
                  activeIndex: _tabIndex,
                  sanctumBadgeCount: pendingCouncilCount,
                  aboutBadgeCount: aboutBadgeCount,
                  onSelect: _handleSelectTab,
                ),
        );
      },
    );
  }
}

class _PhotosensitiveWarningGate extends StatelessWidget {
  const _PhotosensitiveWarningGate({
    required this.performanceMode,
    required this.onTogglePerformance,
    required this.onEnableSafeMode,
    required this.onContinueStandard,
  });

  final bool performanceMode;
  final ValueChanged<bool> onTogglePerformance;
  final VoidCallback onEnableSafeMode;
  final VoidCallback onContinueStandard;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: CodexSectionCard(
                padding: const EdgeInsets.all(22),
                borderColor: p.accent.withValues(alpha: 0.7),
                showGlow: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.visibility_outlined,
                          size: 22,
                          color: p.accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'PHOTOSENSITIVE & MOTION NOTICE',
                            style: CodexTypography.badge(p.accent).copyWith(
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Visual Effects Warning',
                      style: CodexTypography.screenTitle(p.textPrimary),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Codex Catalogue includes flickering, glitching, pulsing text effects, glowing transitions, and atmospheric scenes that may cause discomfort or trigger seizures for people with photosensitive epilepsy.',
                      style: CodexTypography.body(p.textPrimary).copyWith(
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Enabling Safe Motion Mode turns off flickering, glitching, pulsing text, and bright screen-flash transitions while keeping gentle backgrounds.',
                      style: CodexTypography.metadata(p.textMuted).copyWith(
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: p.pillSurface.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Performance Mode (Reduce Lag)',
                                  style: CodexTypography.chip(p.textPrimary),
                                ),
                                Text(
                                  'Tones down mist, particles & heavy animations for slower phones or laptops.',
                                  style: CodexTypography.metadata(p.textMuted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Switch.adaptive(
                            value: performanceMode,
                            activeThumbColor: p.accent,
                            activeTrackColor: p.accent.withValues(alpha: 0.4),
                            onChanged: onTogglePerformance,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    CodexButton(
                      label: 'Enable Safe Motion & Continue',
                      onTap: onEnableSafeMode,
                    ),
                    const SizedBox(height: 10),
                    CodexButton(
                      label: 'Continue with Standard Effects',
                      filled: false,
                      mutedOutline: true,
                      onTap: onContinueStandard,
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

class _StartupPreloadVeil extends StatelessWidget {
  const _StartupPreloadVeil({required this.progress, required this.label});

  final double progress;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final violet = AnomalyClass.cursed.color;
    return Scaffold(
      backgroundColor: const Color(0xFF09060E),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/codexlogo.png',
                  width: 88,
                  height: 88,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.auto_stories, size: 52, color: p.accent),
                ),
                const SizedBox(height: 18),
                Text(
                  'CODEX CATALOGUE',
                  textAlign: TextAlign.center,
                  style: CodexTypography.screenTitle(p.textPrimary)
                      .copyWith(fontSize: 20, letterSpacing: 2.2),
                ),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 4,
                    color: violet.withValues(alpha: 0.22),
                    alignment: Alignment.centerLeft,
                    child: AnimatedFractionallySizedBox(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      widthFactor: progress.clamp(0.05, 1.0),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [violet, p.accent]),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: CodexTypography.metadata(p.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ArcaneNavRail extends StatelessWidget {
  const _ArcaneNavRail({
    required this.tabs,
    this.tabKeys,
    required this.activeIndex,
    required this.user,
    required this.sanctumBadgeCount,
    this.aboutBadgeCount = 0,
    required this.onSelect,
    required this.onLogoTap,
  });

  final List<({String glyph, String label})> tabs;
  final List<GlobalKey>? tabKeys;
  final int activeIndex;
  final AppUser? user;
  final int sanctumBadgeCount;
  final int aboutBadgeCount;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogoTap;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final isDark = p.mode == CodexThemeMode.dark;
    final violet = AnomalyClass.cursed.color;

    return Container(
      width: 224,
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: isDark ? 0.88 : 0.94),
        border: Border(right: BorderSide(color: p.border)),
        boxShadow: [
          BoxShadow(
            color: violet.withValues(alpha: isDark ? 0.10 : 0.04),
            blurRadius: 20,
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: onLogoTap,
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/images/codexlogo.png',
                        width: 38,
                        height: 38,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            Icon(Icons.auto_stories, size: 32, color: p.accent),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'CODEX\nCATALOGUE',
                          style: CodexTypography.dossierTitle(p.textPrimary)
                              .copyWith(fontSize: 13, letterSpacing: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Divider(color: p.border, height: 1),
              const SizedBox(height: 14),
              for (var i = 0; i < tabs.length; i++) ...[
                _RailNavItem(
                  key: tabKeys != null && i < tabKeys!.length ? tabKeys![i] : null,
                  glyph: tabs[i].glyph,
                  label: tabs[i].label,
                  active: activeIndex == i,
                  badgeCount: switch (i) {
                    3 => sanctumBadgeCount,
                    4 => aboutBadgeCount,
                    _ => 0,
                  },
                  badgeColor: i == 4 ? p.accent : null,
                  onTap: () => onSelect(i),
                ),
                const SizedBox(height: 6),
              ],
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: p.pillSurface.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.displayName ?? 'Guest Seeker',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CodexTypography.button(p.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user != null
                          ? '${user!.rankTitle} · Lv.${user!.hierarchyLevel} · ${user!.truthPoints} TP'
                          : 'Uninitiated Guest',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CodexTypography.badge(p.accent),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailNavItem extends StatefulWidget {
  const _RailNavItem({
    super.key,
    required this.glyph,
    required this.label,
    required this.active,
    this.badgeCount = 0,
    this.badgeColor,
    required this.onTap,
  });

  final String glyph;
  final String label;
  final bool active;
  final int badgeCount;
  final Color? badgeColor;
  final VoidCallback onTap;

  @override
  State<_RailNavItem> createState() => _RailNavItemState();
}

class _RailNavItemState extends State<_RailNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final active = widget.active;
    final fg = active ? p.accent : (_hovered ? p.textPrimary : p.textMuted);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? p.accent.withValues(alpha: 0.14)
                : (_hovered
                      ? p.pillSurface.withValues(alpha: 0.55)
                      : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: active
                  ? p.accent.withValues(alpha: 0.65)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Text(widget.glyph, style: TextStyle(fontSize: 17, color: fg)),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  widget.label,
                  style: CodexTypography.dossierLabel(
                    fg,
                    active: active,
                  ).copyWith(fontSize: 13.5),
                ),
              ),
              if (widget.badgeCount > 0)
                Builder(
                  builder: (_) {
                    final badgeColor = widget.badgeColor ?? p.danger;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: badgeColor.withValues(alpha: 0.75),
                        ),
                      ),
                      child: Text(
                        '${widget.badgeCount}',
                        style: CodexTypography.badge(badgeColor),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArcaneBottomNavBar extends StatelessWidget {
  const _ArcaneBottomNavBar({
    required this.tabs,
    this.tabKeys,
    required this.activeIndex,
    required this.sanctumBadgeCount,
    this.aboutBadgeCount = 0,
    required this.onSelect,
  });

  final List<({String glyph, String label})> tabs;
  final List<GlobalKey>? tabKeys;
  final int activeIndex;
  final int sanctumBadgeCount;
  final int aboutBadgeCount;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final isDark = p.mode == CodexThemeMode.dark;
    return Container(
      height: 66,
      decoration: BoxDecoration(
        color: p.surface.withValues(alpha: isDark ? 0.94 : 0.98),
        border: Border(top: BorderSide(color: p.border)),
      ),
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++)
            _NavTab(
              tabKey: tabKeys != null && i < tabKeys!.length ? tabKeys![i] : null,
              glyph: tabs[i].glyph,
              label: tabs[i].label,
              active: activeIndex == i,
              badgeCount: switch (i) {
                3 => sanctumBadgeCount,
                4 => aboutBadgeCount,
                _ => 0,
              },
              badgeColor: i == 4 ? p.accent : null,
              onTap: () => onSelect(i),
            ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    this.tabKey,
    required this.glyph,
    required this.label,
    required this.active,
    this.badgeCount = 0,
    this.badgeColor,
    required this.onTap,
  });

  final GlobalKey? tabKey;
  final String glyph;
  final String label;
  final bool active;
  final int badgeCount;
  final Color? badgeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final color = active ? p.accent : p.textMuted;
    return Expanded(
      child: GestureDetector(
        key: tabKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: active ? 28 : 0,
              height: 2,
              margin: const EdgeInsets.only(bottom: 5),
              decoration: BoxDecoration(
                color: active ? p.accent : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: p.accent.withValues(alpha: 0.65),
                          blurRadius: 6,
                        ),
                      ]
                    : null,
              ),
            ),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Text(glyph, style: TextStyle(fontSize: 18, color: color)),
                if (badgeCount > 0)
                  Positioned(
                    top: -3,
                    right: -10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: badgeColor ?? p.danger,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$badgeCount',
                        style: CodexTypography.badge(
                          badgeColor != null ? p.onAccent : Colors.white,
                        ).copyWith(
                          fontSize: 9.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CodexTypography.navLabel(color, active: active),
            ),
          ],
        ),
      ),
    );
  }
}

/// Smoothly slides between retained tab subtrees using ease-in / ease-out curves
/// while keeping offscreen tabs paused via [Offstage] and [TickerMode].
class _SlidingTabViewport extends StatefulWidget {
  const _SlidingTabViewport({
    required this.activeIndex,
    required this.children,
  });

  final int activeIndex;
  final List<Widget> children;

  @override
  State<_SlidingTabViewport> createState() => _SlidingTabViewportState();
}

class _SlidingTabViewportState extends State<_SlidingTabViewport>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  late int _currentIndex;
  int? _previousIndex;
  double _direction = 1.0;
  int _transitionToken = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.activeIndex;
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 280),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _previousIndex = null);
          }
        });
  }

  @override
  void didUpdateWidget(covariant _SlidingTabViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.activeIndex != _currentIndex) {
      final disableAnimations = CodexRenderModeScope.isPerformanceMode(context);

      if (disableAnimations) {
        _transitionToken++;
        _previousIndex = null;
        _currentIndex = widget.activeIndex;
        _controller.value = 1.0;
        return;
      }

      final previousIndex = _currentIndex;
      _direction = widget.activeIndex > previousIndex ? 1.0 : -1.0;
      _previousIndex = previousIndex;
      _currentIndex = widget.activeIndex;

      // Mount and lay out the incoming tab at its start transform first,
      // then start the controller on the next frame so Web/Edge doesn't burn
      // transition time on first-frame layout/rasterization.
      _controller.stop();
      _controller.value = 0.0;
      final token = ++_transitionToken;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || token != _transitionToken) return;
        _controller.forward(from: 0.0);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final isAnimating =
        _previousIndex != null &&
        (_controller.isAnimating || _controller.value < 1.0);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < widget.children.length; i++)
            _buildTabChild(index: i, isAnimating: isAnimating),
          if (isAnimating)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: ArcanePageSweepPainter(
                      progress: _controller,
                      direction: _direction,
                      palette: p,
                    ),
                    size: Size.infinite,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabChild({required int index, required bool isAnimating}) {
    final isActive = index == _currentIndex;
    final isOutgoing = isAnimating && index == _previousIndex;
    final isVisible = isActive || isOutgoing;

    if (!isVisible) {
      return Offstage(
        offstage: true,
        child: TickerMode(
          enabled: false,
          child: RepaintBoundary(child: widget.children[index]),
        ),
      );
    }

    if (!isAnimating) {
      return TickerMode(
        enabled: isActive,
        child: RepaintBoundary(child: widget.children[index]),
      );
    }

    if (isActive) {
      return CodexBookLeafTransform(
        animation: _controller,
        isIncoming: true,
        direction: _direction,
        child: widget.children[index],
      );
    }

    return IgnorePointer(
      child: CodexBookLeafTransform(
        animation: _controller,
        isIncoming: false,
        direction: _direction,
        fadeOutgoing: true,
        child: widget.children[index],
      ),
    );
  }
}
