import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../models/hierarchy_roster_entry.dart';
import '../../providers/codex_providers.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_rich_text.dart';
import 'about_role_data.dart';
import 'widgets/about_tarot_card.dart';

bool get _isWidgetTestBinding =>
    WidgetsBinding.instance.runtimeType.toString().contains('Test');

/// Navigates to [AboutRoleDetailScreen] with a slow zoom-and-fade route
/// transition so the tarot card's SVG illustration expands seamlessly via Hero.
Future<void> openAboutRoleDetail(
  BuildContext context,
  AboutTarotRoleSpec role,
) {
  final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      transitionDuration: disableAnim
          ? Duration.zero
          : const Duration(milliseconds: 520),
      reverseTransitionDuration: disableAnim
          ? Duration.zero
          : const Duration(milliseconds: 400),
      pageBuilder: (_, _, _) => AboutRoleDetailScreen(role: role),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (disableAnim) return child;
        final fade = CurvedAnimation(
          parent: animation,
          curve: const Interval(0.15, 1.0, curve: Curves.easeOutCubic),
        );
        return FadeTransition(opacity: fade, child: child);
      },
    ),
  );
}

class AboutRoleDetailScreen extends ConsumerStatefulWidget {
  const AboutRoleDetailScreen({super.key, required this.role});

  final AboutTarotRoleSpec role;

  @override
  ConsumerState<AboutRoleDetailScreen> createState() =>
      _AboutRoleDetailScreenState();
}

class _AboutRoleDetailScreenState extends ConsumerState<AboutRoleDetailScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _auraCtrl;
  bool _sealing = false;

  @override
  void initState() {
    super.initState();
    _auraCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnim =
        CodexRenderModeScope.isSafeMode(context) ||
        CodexRenderModeScope.isPerformanceMode(context) ||
        _isWidgetTestBinding;
    if (disableAnim) {
      if (_auraCtrl.isAnimating) _auraCtrl.stop();
      _auraCtrl.value = 0.55;
    } else if (!_auraCtrl.isAnimating) {
      _auraCtrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _auraCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAndSealCalling(AppUser user, String branchTitle) async {
    if (_sealing) return;
    final p = context.codex;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: Text(
          'Seal Calling: $branchTitle?',
          style: CodexTypography.button(p.textPrimary),
        ),
        content: Text(
          'You are about to permanently choose $branchTitle for Level ${user.hierarchyLevel}. Once confirmed, this choice cannot be changed.',
          style: CodexTypography.body(p.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: CodexTypography.chip(p.textMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Confirm Calling',
              style: CodexTypography.chip(p.accent),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _sealing = true);
    try {
      if (ref.read(firebaseReadyProvider)) {
        await ref
            .read(firestoreServiceProvider)
            .updateUserBranch(user: user, branch: branchTitle);
      }
      if (!mounted) return;
      showCodexToast(context, 'Calling sealed: $branchTitle');
    } catch (e) {
      if (!mounted) return;
      showCodexToast(context, 'Unable to seal calling: $e');
    } finally {
      if (mounted) setState(() => _sealing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final role = widget.role;
    final userAsync = ref.watch(currentUserProvider);
    final user = userAsync.hasError ? null : userAsync.valueOrNull;
    if (user != null && user.role.isAdmin && ref.read(firebaseReadyProvider)) {
      final adminUsers = ref.watch(allUsersProvider).valueOrNull;
      if (adminUsers != null && adminUsers.isNotEmpty) {
        unawaited(
          ref.read(firestoreServiceProvider).backfillHierarchyRoster(adminUsers),
        );
      }
    }
    final assignedRosterAsync = ref.watch(
      assignedUsersForTarotRoleProvider(role.id),
    );
    final isAssigned = user?.assignedTarotRoleId == role.id;
    final canSelect = user?.canSelectTarotRole(role.id) ?? false;
    final branchTitle = AppUser.branchTitleForTarotId(role.id);
    final roleTierLevel = branchTitle == null
        ? null
        : AppUser.level2Branches.contains(branchTitle)
        ? 2
        : AppUser.level3Branches.contains(branchTitle)
        ? 3
        : null;
    final isSameTierLocked =
        user != null &&
        roleTierLevel != null &&
        user.hierarchyLevel == roleTierLevel &&
        !user.hasPendingBranchChoice;
    final isDark = p.mode == CodexThemeMode.dark;
    final frameBorder = isDark
        ? const Color(0xFF5E4A26)
        : Color.lerp(p.border, p.accent, 0.4)!;

    return Scaffold(
      backgroundColor: p.background,
      body: CodexAmbientBackground(
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CodexIconPillButton(
                          label: '‹ About Us',
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: p.pillSurface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: p.accent.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            'ARCANA ${role.numeral}',
                            style: CodexTypography.badge(p.accent).copyWith(
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Center(
                      child: AnimatedBuilder(
                        animation: _auraCtrl,
                        builder: (context, child) {
                          final wave = Curves.easeInOutSine.transform(
                            _auraCtrl.value,
                          );
                          final breatheScale = 1.0 + (wave * 0.025);
                          return Transform.scale(
                            scale: breatheScale,
                            child: Container(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                14,
                                16,
                                18,
                              ),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Color.lerp(
                                    frameBorder,
                                    p.accent,
                                    0.35 + (wave * 0.4),
                                  )!,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: p.accent.withValues(
                                      alpha: 0.14 + (wave * 0.12),
                                    ),
                                    blurRadius: 24 + (wave * 10),
                                    spreadRadius: 1,
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    role.numeral,
                                    style: CodexTypography.dossierTitle(
                                      p.accent,
                                    ).copyWith(fontSize: 13),
                                  ),
                                  const SizedBox(height: 10),
                                  Hero(
                                    tag: 'about_tarot_${role.id}',
                                    child: Material(
                                      type: MaterialType.transparency,
                                      child: AboutTarotIllustration(
                                        role: role,
                                        size: 240,
                                        motionProgress: 0.45 + (wave * 0.55),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    role.title,
                                    style: CodexTypography.screenTitle(
                                      p.textPrimary,
                                    ).copyWith(fontSize: 18),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      role.levelLabel,
                      textAlign: TextAlign.center,
                      style: CodexTypography.badge(p.accent).copyWith(
                        fontSize: 11,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      role.title,
                      textAlign: TextAlign.center,
                      style: CodexTypography.screenTitle(
                        p.textPrimary,
                      ).copyWith(fontSize: 26),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      role.tierSubtitle,
                      textAlign: TextAlign.center,
                      style: CodexTypography.body(p.textMuted),
                    ),
                    const SizedBox(height: 14),
                    Center(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: p.border),
                            ),
                            child: Text(
                              role.standingSummary,
                              style: CodexTypography.chip(p.accent),
                            ),
                          ),
                          if (isAssigned)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: p.accent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'CURRENTLY ASSIGNED',
                                style: CodexTypography.badge(p.onAccent)
                                    .copyWith(letterSpacing: 0.9),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    CodexSectionCard(
                      padding: const EdgeInsets.all(16),
                      glowColor: p.accent,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Archival Calling',
                            style: CodexTypography.dossierTitle(p.accent),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            role.loreDescription,
                            style: CodexTypography.body(
                              p.textPrimary,
                            ).copyWith(height: 1.55),
                          ),
                          const SizedBox(height: 14),
                          Divider(color: p.border, height: 1),
                          const SizedBox(height: 12),
                          Text(
                            'THRESHOLD & AUTHORITY',
                            style: CodexTypography.badge(
                              p.accent,
                            ).copyWith(letterSpacing: 1.1),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            role.unlockRequirement,
                            style: CodexTypography.body(p.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CodexSectionCard(
                      padding: const EdgeInsets.all(16),
                      showGlow: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Duties & Privileges',
                            style: CodexTypography.dossierTitle(p.textPrimary),
                          ),
                          const SizedBox(height: 10),
                          for (var i = 0; i < role.duties.length; i++) ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '✦',
                                  style: CodexTypography.badge(p.accent),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    role.duties[i],
                                    style: CodexTypography.body(
                                      p.textPrimary,
                                    ).copyWith(height: 1.5),
                                  ),
                                ),
                              ],
                            ),
                            if (i < role.duties.length - 1)
                              const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                    if (canSelect && branchTitle != null) ...[
                      const SizedBox(height: 14),
                      _CallingSelectionCard(
                        title: 'SEAL LEVEL ${user!.hierarchyLevel} CALLING',
                        body:
                            'Choosing ${role.title} permanently binds your Level ${user.hierarchyLevel} path. Once confirmed, this choice cannot be changed.',
                        buttonLabel: _sealing
                            ? 'Sealing Calling...'
                            : 'Choose ${role.title} as Calling',
                        onChoose: _sealing
                            ? null
                            : () => _confirmAndSealCalling(user, branchTitle),
                      ),
                    ] else if (isSameTierLocked) ...[
                      const SizedBox(height: 14),
                      _CallingSelectionCard(
                        title: isAssigned ? 'CALLING SEALED' : 'CALLING LOCKED',
                        body: isAssigned
                            ? 'Your Level ${user.hierarchyLevel} calling is permanently sealed as $branchTitle.'
                            : 'Your Level ${user.hierarchyLevel} calling is permanently sealed as ${user.activeBranch} and cannot be changed.',
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (role.isMystery)
                      _ThroneGlitchCard(auraAnimation: _auraCtrl)
                    else
                      _AssignedKeepersCard(
                        roleTitle: role.title,
                        assignedAsync: assignedRosterAsync,
                        currentUserId: user?.uid,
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

class _CallingSelectionCard extends StatelessWidget {
  const _CallingSelectionCard({
    required this.title,
    required this.body,
    this.buttonLabel,
    this.onChoose,
  });

  final String title;
  final String body;
  final String? buttonLabel;
  final VoidCallback? onChoose;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final selectable = buttonLabel != null;

    return CodexSectionCard(
      padding: const EdgeInsets.all(16),
      borderColor: selectable ? p.accent.withValues(alpha: 0.85) : null,
      glowColor: selectable ? p.accent : null,
      showGlow: selectable,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: CodexTypography.badge(p.accent).copyWith(letterSpacing: 1.1),
          ),
          const SizedBox(height: 6),
          Text(body, style: CodexTypography.body(p.textMuted)),
          if (buttonLabel != null) ...[
            const SizedBox(height: 14),
            CodexButton(label: buttonLabel!, onTap: onChoose),
          ],
        ],
      ),
    );
  }
}

class _AssignedKeepersCard extends StatelessWidget {
  const _AssignedKeepersCard({
    required this.roleTitle,
    required this.assignedAsync,
    this.currentUserId,
  });

  final String roleTitle;
  final AsyncValue<List<HierarchyRosterEntry>> assignedAsync;
  final String? currentUserId;

  String _initial(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final entries = assignedAsync.valueOrNull;

    return CodexSectionCard(
      padding: const EdgeInsets.all(16),
      showGlow: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Assigned Keepers',
                  style: CodexTypography.dossierTitle(p.textPrimary),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: p.pillSurface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.border),
                ),
                child: Text(
                  entries != null ? '${entries.length}' : '…',
                  style: CodexTypography.badge(p.accent),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          switch (assignedAsync) {
            AsyncLoading() when entries == null => Text(
              'Loading assigned keepers...',
              style: CodexTypography.body(p.textMuted),
            ),
            _ when entries == null || entries.isEmpty => Text(
              'No keepers are currently assigned to $roleTitle.',
              style: CodexTypography.body(p.textMuted),
            ),
            _ => Column(
              children: [
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) Divider(color: p.border, height: 14),
                  _AssignedKeeperRow(
                    entry: entries[i],
                    initial: _initial(entries[i].displayName),
                    isYou: currentUserId != null &&
                        entries[i].uid == currentUserId,
                  ),
                ],
              ],
            ),
          },
        ],
      ),
    );
  }
}

class _AssignedKeeperRow extends StatelessWidget {
  const _AssignedKeeperRow({
    required this.entry,
    required this.initial,
    required this.isYou,
  });

  final HierarchyRosterEntry entry;
  final String initial;
  final bool isYou;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isYou
                ? p.accent.withValues(alpha: 0.2)
                : p.pillSurface,
            border: Border.all(
              color: isYou ? p.accent : p.border,
            ),
          ),
          child: Text(
            initial,
            style: CodexTypography.badge(isYou ? p.accent : p.textPrimary),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  entry.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CodexTypography.button(p.textPrimary),
                ),
              ),
              if (isYou) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'YOU',
                    style: CodexTypography.badge(p.onAccent).copyWith(
                      fontSize: 9,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: p.pillSurface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.border),
          ),
          child: Text(
            '✦ ${entry.truthPoints} TP',
            style: CodexTypography.badge(p.accent),
          ),
        ),
      ],
    );
  }
}

class _ThroneGlitchCard extends StatelessWidget {
  const _ThroneGlitchCard({required this.auraAnimation});

  final Animation<double> auraAnimation;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final violet = AnomalyClass.cursed.color;
    final safeMode = CodexRenderModeScope.isSafeMode(context);
    final perfMode = CodexRenderModeScope.isPerformanceMode(context);

    return AnimatedBuilder(
      animation: auraAnimation,
      builder: (context, _) {
        final v = auraAnimation.value;
        final burst =
            !safeMode &&
            !perfMode &&
            ((v > 0.18 && v < 0.24) || (v > 0.72 && v < 0.78));
        final jitterX = (_isWidgetTestBinding || safeMode || perfMode)
            ? 0.0
            : (burst ? math.sin(v * 90) * 2.4 : math.sin(v * 24) * 0.5);
        final borderColor = Color.lerp(p.danger, violet, v)!;

        return CodexSectionCard(
          padding: const EdgeInsets.all(16),
          showGlow: !perfMode,
          borderColor: borderColor.withValues(alpha: burst ? 0.95 : 0.7),
          glowColor: burst ? p.danger : violet,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CodexRichText(
                          content: '[fx=glitch]ASSIGNED KEEPERS[/fx]',
                          baseFontSize: 13.5,
                          viewerLevelOverride: 0,
                        ),
                        CodexRichText(
                          content: '[fx=corrupted,glitch]SEAT X[/fx]',
                          baseFontSize: 13.5,
                          viewerLevelOverride: 0,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: p.danger.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: borderColor.withValues(alpha: 0.8),
                      ),
                    ),
                    child: Text(
                      '1',
                      style: CodexTypography.badge(p.danger).copyWith(
                        shadows: [
                          Shadow(
                            color: violet.withValues(alpha: 0.85),
                            offset: const Offset(1.2, 0),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                height: 1.5,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      p.danger.withValues(alpha: 0.75),
                      violet.withValues(alpha: 0.75),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Transform.translate(
                offset: Offset(jitterX, 0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      p.background,
                      violet,
                      burst ? 0.16 : 0.08,
                    ),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: borderColor.withValues(alpha: 0.65),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 42,
                        height: 42,
                        child: CustomPaint(
                          painter: _ThroneEmblemPainter(
                            primary: p.accent,
                            glitchA: p.danger,
                            glitchB: violet,
                            phase: v,
                            burst: burst,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                CodexRichText(
                                  content: '[fx=expunged,glitch]SOVEREIGN[/fx]',
                                  baseFontSize: 13.5,
                                  viewerLevelOverride: 0,
                                ),
                                CodexRichText(
                                  content: '[fx=glitch]THE THRONE[/fx]',
                                  baseFontSize: 13.5,
                                  viewerLevelOverride: 0,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                CodexRichText(
                                  content:
                                      '[fx=corrupted,glitch]PUPPETEER[/fx]',
                                  baseFontSize: 12,
                                  viewerLevelOverride: 0,
                                ),
                                CodexRichText(
                                  content: '[fx=expunged]UID-000[/fx]',
                                  baseFontSize: 12,
                                  viewerLevelOverride: 0,
                                ),
                                CodexRichText(
                                  content: '[fx=corrupted,glitch]99999[/fx]',
                                  baseFontSize: 11.5,
                                  viewerLevelOverride: 0,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  CodexRichText(
                    content: '[fx=expunged]IDENTITY[/fx]',
                    baseFontSize: 11,
                    viewerLevelOverride: 0,
                  ),
                  CodexRichText(
                    content: '[fx=corrupted,glitch]SIGNAL BREACH[/fx]',
                    baseFontSize: 11,
                    viewerLevelOverride: 0,
                  ),
                  CodexRichText(
                    content: '[fx=expunged]LEDGER[/fx]',
                    baseFontSize: 11,
                    viewerLevelOverride: 0,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ThroneEmblemPainter extends CustomPainter {
  const _ThroneEmblemPainter({
    required this.primary,
    required this.glitchA,
    required this.glitchB,
    required this.phase,
    required this.burst,
  });

  final Color primary;
  final Color glitchA;
  final Color glitchB;
  final double phase;
  final bool burst;

  void _paintThrone(Canvas canvas, Size size, Paint paint, Offset shift) {
    final w = size.width;
    final h = size.height;
    canvas.save();
    canvas.translate(shift.dx, shift.dy);

    // Floating three-point crown above the throne
    final crown = Path()
      ..moveTo(w * 0.34, h * 0.24)
      ..lineTo(w * 0.37, h * 0.12)
      ..lineTo(w * 0.45, h * 0.19)
      ..lineTo(w * 0.50, h * 0.08)
      ..lineTo(w * 0.55, h * 0.19)
      ..lineTo(w * 0.63, h * 0.12)
      ..lineTo(w * 0.66, h * 0.24)
      ..close();
    canvas.drawPath(crown, paint);

    // High throne backrest and side spires
    final backrest = Path()
      ..moveTo(w * 0.32, h * 0.64)
      ..lineTo(w * 0.32, h * 0.32)
      ..lineTo(w * 0.50, h * 0.25)
      ..lineTo(w * 0.68, h * 0.32)
      ..lineTo(w * 0.68, h * 0.64);
    canvas.drawPath(backrest, paint);

    // Left and right armrests + pillars
    canvas.drawLine(Offset(w * 0.23, h * 0.54), Offset(w * 0.32, h * 0.54), paint);
    canvas.drawLine(Offset(w * 0.68, h * 0.54), Offset(w * 0.77, h * 0.54), paint);
    canvas.drawLine(Offset(w * 0.24, h * 0.54), Offset(w * 0.24, h * 0.78), paint);
    canvas.drawLine(Offset(w * 0.76, h * 0.54), Offset(w * 0.76, h * 0.78), paint);

    // Seat & stepped dais
    canvas.drawRect(
      Rect.fromLTRB(w * 0.24, h * 0.64, w * 0.76, h * 0.74),
      paint,
    );
    canvas.drawLine(Offset(w * 0.16, h * 0.82), Offset(w * 0.84, h * 0.82), paint);
    canvas.drawLine(Offset(w * 0.10, h * 0.90), Offset(w * 0.90, h * 0.90), paint);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final dx = burst ? 2.1 : 1.0;
    final glitchPaintA = Paint()
      ..color = glitchA.withValues(alpha: burst ? 0.8 : 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final glitchPaintB = Paint()
      ..color = glitchB.withValues(alpha: burst ? 0.8 : 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final mainPaint = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;

    _paintThrone(canvas, size, glitchPaintA, Offset(-dx, -0.4));
    _paintThrone(canvas, size, glitchPaintB, Offset(dx, 0.4));
    _paintThrone(canvas, size, mainPaint, Offset.zero);

    // Horizontal corruption scanline slice
    final sliceY = size.height * (0.25 + (phase * 0.55));
    final slicePaint = Paint()
      ..color = glitchA.withValues(alpha: burst ? 0.75 : 0.35)
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(0, sliceY),
      Offset(size.width, sliceY),
      slicePaint,
    );
  }

  @override
  bool shouldRepaint(_ThroneEmblemPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.burst != burst ||
      oldDelegate.primary != primary;
}
