import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../models/lore_entry.dart';
import '../../providers/codex_providers.dart';
import '../../services/auth_service.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../auth/auth_screen.dart';
import '../council/council_screen.dart';
import 'sanctum_settings_screen.dart';

class SanctumScreen extends ConsumerStatefulWidget {
  const SanctumScreen({super.key, this.onShowLanding, this.onSignedOut});

  final VoidCallback? onShowLanding;
  final VoidCallback? onSignedOut;

  @override
  ConsumerState<SanctumScreen> createState() => _SanctumScreenState();
}

class _SanctumScreenState extends ConsumerState<SanctumScreen> {
  bool _signingOut = false;

  void _openSettings() {
    Navigator.of(
      context,
      rootNavigator: true,
    ).push(buildCodexSlideRoute(const SanctumSettingsScreen()));
  }

  void _openAuth() {
    Navigator.of(context, rootNavigator: true).push(
      buildCodexSlideRoute<void>(
        const AuthScreen(initialSignUp: true),
        duration: const Duration(milliseconds: 220),
        reverseDuration: const Duration(milliseconds: 80),
      ),
    );
  }

  Future<void> _handleSignOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      await ref.read(authServiceProvider).signOut();
      ref.invalidate(currentUserProvider);
      ref.invalidate(authorSubmissionsProvider);
      ref.invalidate(pendingArtifactsProvider);
      for (final div in const [
        ArchiveDivision.realms,
        ArchiveDivision.groupsOfInterest,
        ArchiveDivision.entities,
      ]) {
        ref.invalidate(pendingLoreEntriesProvider(div));
        ref.invalidate(authorLoreSubmissionsProvider(div));
      }
      if (!mounted) return;
      showCodexToast(context, 'Signed out');
      (widget.onSignedOut ?? widget.onShowLanding)?.call();
    } catch (e) {
      if (!mounted) return;
      showCodexToast(context, AuthService.formatAuthError(e));
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final userAsync = ref.watch(currentUserProvider);
    final user = userAsync.hasError ? null : userAsync.valueOrNull;
    final vaultCount = ref.watch(vaultProvider).length;
    var submissionCount =
        ref.watch(authorSubmissionsProvider).valueOrNull?.length ?? 0;
    for (final div in const [
      ArchiveDivision.realms,
      ArchiveDivision.groupsOfInterest,
      ArchiveDivision.entities,
    ]) {
      submissionCount +=
          ref.watch(authorLoreSubmissionsProvider(div)).valueOrNull?.length ??
          0;
    }
    final pendingCount = ref.watch(totalPendingCouncilCountProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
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
                      'SANCTUM',
                      style: CodexTypography.screenTitle(
                        p.textPrimary,
                      ).copyWith(letterSpacing: 1.5),
                    ),
                    Text(
                      'Seeker profile & credentials',
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ],
                ),
              ),
              CodexIconPillButton(
                label: '⚙ Settings',
                onTap: _openSettings,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _ProfileHeroCard(
            user: user,
            onEditName: user == null
                ? null
                : () => showEditDisplayNameDialog(context, ref, user),
          ),
          const SizedBox(height: 12),
          _ProfileStatsStrip(
            truthPoints: user?.truthPoints ?? 0,
            vaultSaves: vaultCount,
            transcriptions: submissionCount,
          ),
          if (userAsync.hasError) ...[
            const SizedBox(height: 10),
            CodexSectionCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(Icons.sync_problem_outlined, size: 18, color: p.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Profile sync interrupted.',
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ),
                  CodexIconPillButton(
                    label: 'Retry',
                    onTap: () => ref.invalidate(currentUserProvider),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          CodexSectionCard(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ProfileMenuRow(
                  icon: Icons.settings_outlined,
                  title: 'Settings',
                  subtitle: 'Archive Appearance, reader typography & account',
                  onTap: _openSettings,
                ),
                if (user != null && user.role.isCouncil) ...[
                  Divider(color: p.border, height: 1),
                  _ProfileMenuRow(
                    icon: Icons.gavel_outlined,
                    title: 'Open Council Chamber',
                    subtitle: pendingCount > 0
                        ? '$pendingCount pending submission${pendingCount == 1 ? '' : 's'} awaiting review'
                        : 'Review pending submissions & canonize catalogue logs',
                    accentColor: p.accent,
                    badgeCount: pendingCount,
                    onTap: () => Navigator.of(
                      context,
                      rootNavigator: true,
                    ).push(buildCodexSlideRoute(const CouncilScreen())),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (user == null)
            CodexButton(
              label: 'Sign Up / Sign In',
              onTap: _openAuth,
            )
          else
            CodexButton(
              label: _signingOut ? 'Signing Out...' : 'Sign Out',
              filled: false,
              mutedOutline: true,
              onTap: _signingOut ? null : _handleSignOut,
            ),
        ],
      ),
    );
  }
}

class _ProfileHeroCard extends StatelessWidget {
  const _ProfileHeroCard({required this.user, this.onEditName});

  final AppUser? user;
  final VoidCallback? onEditName;

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _formatJoined(DateTime date) =>
      'Member since ${_months[(date.month - 1).clamp(0, 11)]} ${date.year}';

  String _initials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final violet = AnomalyClass.cursed.color;
    final current = user;
    final displayName = current?.displayName ?? 'Uninitiated Guest';
    final roleLine = current != null
        ? '${current.rankTitle} · Level ${current.hierarchyLevel}'
        : 'Guest Seeker · Uninitiated';

    return CodexSectionCard(
      padding: EdgeInsets.zero,
      glowColor: current != null ? p.accent : violet,
      child: Column(
        children: [
          Container(
            height: 62,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(8),
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  violet.withValues(alpha: 0.28),
                  p.accent.withValues(alpha: 0.22),
                ],
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -32),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.surface,
                      border: Border.all(color: p.accent, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: (current != null ? p.accent : violet)
                              .withValues(alpha: 0.30),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                    child: current != null
                        ? Text(
                            _initials(displayName),
                            style: CodexTypography.screenTitle(
                              p.accent,
                            ).copyWith(fontSize: 26),
                          )
                        : Image.asset(
                            'assets/images/codexlogo.png',
                            width: 40,
                            height: 40,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.auto_stories,
                              size: 30,
                              color: p.accent,
                            ),
                          ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          displayName,
                          textAlign: TextAlign.center,
                          style: CodexTypography.screenTitle(
                            p.textPrimary,
                          ).copyWith(fontSize: 20),
                        ),
                      ),
                      if (onEditName != null)
                        IconButton(
                          tooltip: 'Edit display name',
                          visualDensity: VisualDensity.compact,
                          iconSize: 17,
                          color: p.accent,
                          onPressed: onEditName,
                          icon: const Icon(Icons.edit_outlined),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.pillSurface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: p.accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Text(
                      roleLine,
                      style: CodexTypography.badge(p.accent),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    current != null
                        ? '${current.email} · ${_formatJoined(current.createdAt)}'
                        : 'Sign up to receive The Mark and unlock full archive logs.',
                    textAlign: TextAlign.center,
                    style: CodexTypography.metadata(p.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStatsStrip extends StatelessWidget {
  const _ProfileStatsStrip({
    required this.truthPoints,
    required this.vaultSaves,
    required this.transcriptions,
  });

  final int truthPoints;
  final int vaultSaves;
  final int transcriptions;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            label: 'Truth Points',
            value: '✦ $truthPoints',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            label: 'Vault Saves',
            value: '$vaultSaves',
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatTile(
            label: 'Transcriptions',
            value: '$transcriptions',
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return CodexSectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CodexTypography.dossierTitle(p.accent),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CodexTypography.badge(p.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuRow extends StatelessWidget {
  const _ProfileMenuRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.accentColor,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? accentColor;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final fg = accentColor ?? p.textPrimary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.pillSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(icon, size: 19, color: accentColor ?? p.accent),
                ),
                if (badgeCount > 0)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: p.danger,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.surface, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: CodexTypography.button(fg)),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CodexTypography.metadata(p.textMuted),
                  ),
                ],
              ),
            ),
            if (badgeCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: p.danger.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.danger.withValues(alpha: 0.75)),
                ),
                child: Text(
                  '$badgeCount pending',
                  style: CodexTypography.badge(p.danger),
                ),
              ),
            ],
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, size: 18, color: p.textMuted),
          ],
        ),
      ),
    );
  }
}
