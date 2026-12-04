import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../providers/codex_providers.dart';
import '../../services/auth_service.dart';
import '../../services/github_image_service.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_tutorial_dialog.dart';
import '../../widgets/codex_update_prompt.dart';

Future<String?> showEditDisplayNameDialog(
  BuildContext context,
  WidgetRef ref,
  AppUser user,
) async {
  return showDialog<String>(
    context: context,
    builder: (_) => _EditDisplayNameDialog(user: user, ref: ref),
  );
}

class _EditDisplayNameDialog extends StatefulWidget {
  const _EditDisplayNameDialog({required this.user, required this.ref});

  final AppUser user;
  final WidgetRef ref;

  @override
  State<_EditDisplayNameDialog> createState() => _EditDisplayNameDialogState();
}

class _EditDisplayNameDialogState extends State<_EditDisplayNameDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: widget.user.displayName,
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final next = _ctrl.text.trim();
    if (next.length < 2) {
      setState(() => _error = 'Display name must be at least 2 characters.');
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });

    try {
      if (widget.ref.read(firebaseReadyProvider)) {
        await Future.wait([
          widget.ref.read(authServiceProvider).updateDisplayName(next),
          widget.ref
              .read(firestoreServiceProvider)
              .updateUserDisplayName(userId: widget.user.uid, displayName: next),
        ]);
        widget.ref.invalidate(currentUserProvider);
      }
      if (!mounted) return;
      showCodexToast(context, 'Display name updated to $next');
      Navigator.of(context).pop(next);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = AuthService.formatAuthError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: p.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'EDIT SEEKER NAME',
                style: CodexTypography.dossierTitle(p.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                'This title appears across your profile and transcribed logs.',
                style: CodexTypography.metadata(p.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _ctrl,
                style: CodexTypography.body(p.textPrimary),
                decoration: const InputDecoration(hintText: 'Seeker display name'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: CodexTypography.metadata(p.danger)),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: CodexButton(
                      label: 'Cancel',
                      filled: false,
                      mutedOutline: true,
                      onTap: _saving ? null : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CodexButton(
                      label: _saving ? 'Saving...' : 'Save Name',
                      onTap: _saving ? null : _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SanctumSettingsScreen extends ConsumerStatefulWidget {
  const SanctumSettingsScreen({super.key});

  @override
  ConsumerState<SanctumSettingsScreen> createState() =>
      _SanctumSettingsScreenState();
}

class _SanctumSettingsScreenState extends ConsumerState<SanctumSettingsScreen> {
  final _ownerCtrl = TextEditingController();
  final _repoCtrl = TextEditingController();
  final _branchCtrl = TextEditingController(text: 'main');
  final _patCtrl = TextEditingController();
  bool _loadedGithub = false;
  bool _savingGithub = false;
  GithubConfig? _loadedGithubCfg;

  @override
  void dispose() {
    _ownerCtrl.dispose();
    _repoCtrl.dispose();
    _branchCtrl.dispose();
    _patCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadGithubConfig() async {
    if (_loadedGithub) return;
    _loadedGithub = true;
    final cfg = await ref.read(githubImageServiceProvider).loadConfig();
    if (!mounted) return;
    _ownerCtrl.text = cfg.owner;
    _repoCtrl.text = cfg.repo;
    _branchCtrl.text = cfg.branch;
    _patCtrl.text = cfg.pat;
    setState(() => _loadedGithubCfg = cfg);
  }

  Future<void> _saveGithubConfig() async {
    if (_savingGithub) return;
    setState(() => _savingGithub = true);
    try {
      final service = ref.read(githubImageServiceProvider);
      final cfg = GithubConfig(
        owner: _ownerCtrl.text.trim(),
        repo: _repoCtrl.text.trim(),
        branch: _branchCtrl.text.trim().isEmpty
            ? 'main'
            : _branchCtrl.text.trim(),
        pat: _patCtrl.text.trim(),
      );
      if (service.hasRemoteBackend) {
        await service.saveGlobalConfig(cfg);
      } else {
        await service.saveLocalConfig(cfg);
      }
      if (!mounted) return;
      setState(() => _loadedGithubCfg = cfg);
      showCodexToast(
        context,
        service.hasRemoteBackend
            ? 'Global GitHub asset config saved'
            : 'GitHub asset config saved locally',
      );
    } catch (e) {
      if (mounted) {
        showCodexToast(context, 'Failed to save GitHub config: $e');
      }
    } finally {
      if (mounted) setState(() => _savingGithub = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final userAsync = ref.watch(currentUserProvider);
    final user = userAsync.hasError ? null : userAsync.valueOrNull;
    final themeMode = ref.watch(globalThemeModeProvider);
    final readerFontSize = ref.watch(readerFontSizeProvider);
    final safeMode = ref.watch(photosensitiveSafeModeProvider);
    final perfMode = ref.watch(performanceModeProvider);

    if (user != null && user.role.isAdmin) {
      _loadGithubConfig();
    }

    return Scaffold(
      backgroundColor: p.background,
      body: CodexAmbientBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CodexIconPillButton(
                          label: '‹ Sanctum',
                          onTap: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SETTINGS',
                                style: CodexTypography.screenTitle(
                                  p.textPrimary,
                                ).copyWith(letterSpacing: 1.5),
                              ),
                              Text(
                                'Archive appearance, reader typography & account',
                                style: CodexTypography.metadata(p.textMuted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    CodexSectionCard(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Archive Appearance',
                            style: CodexTypography.button(p.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Switch between Dark obsidian, Light manuscript, or Papyrus scroll.',
                            style: CodexTypography.metadata(p.textMuted),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final entry in const [
                                (mode: CodexThemeMode.dark, label: 'Dark'),
                                (mode: CodexThemeMode.light, label: 'Light'),
                                (mode: CodexThemeMode.papyrus, label: 'Papyrus'),
                              ])
                                CodexChip(
                                  label: entry.label,
                                  selected: themeMode == entry.mode,
                                  onTap: () {
                                    ref
                                        .read(globalThemeModeProvider.notifier)
                                        .state = entry.mode;
                                    ref
                                        .read(
                                          readerThemeOverrideProvider.notifier,
                                        )
                                        .state = null;
                                  },
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CodexSectionCard(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reader Typography',
                            style: CodexTypography.button(p.textPrimary),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Choose the default base font size when reading archived logs.',
                            style: CodexTypography.metadata(p.textMuted),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final opt in const [
                                (size: 13.0, label: 'Small · 13'),
                                (size: 17.0, label: 'Medium · 17'),
                                (size: 21.0, label: 'Large · 21'),
                              ])
                                CodexChip(
                                  label: opt.label,
                                  selected: (readerFontSize - opt.size).abs() < 1.0,
                                  onTap: () => ref
                                      .read(readerFontSizeProvider.notifier)
                                      .state = opt.size,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CodexSectionCard(
                      padding: const EdgeInsets.all(15),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Photosensitive Safe Mode',
                                  style: CodexTypography.button(p.textPrimary),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Stops flickering, glitching, pulsing text effects, and bright screen-flash transitions.',
                                  style: CodexTypography.metadata(p.textMuted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Switch.adaptive(
                            value: safeMode,
                            activeThumbColor: p.accent,
                            activeTrackColor: p.accent.withValues(alpha: 0.4),
                            onChanged: (next) =>
                                CodexAccessibilityPrefs.setSafeMode(ref, next),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CodexSectionCard(
                      padding: const EdgeInsets.all(15),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Performance Mode',
                                  style: CodexTypography.button(p.textPrimary),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Stops background mist, floating particles, blur effects, and heavy shaders to reduce lag on slower devices.',
                                  style: CodexTypography.metadata(p.textMuted),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Switch.adaptive(
                            value: perfMode,
                            activeThumbColor: p.accent,
                            activeTrackColor: p.accent.withValues(alpha: 0.4),
                            onChanged: (next) =>
                                CodexAccessibilityPrefs.setPerformanceMode(
                                  ref,
                                  next,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    CodexSectionCard(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Guided Tutorials',
                            style: CodexTypography.button(p.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Replay step-by-step walkthroughs for navigating the Archive and creating Codex entries.',
                            style: CodexTypography.metadata(p.textMuted),
                          ),
                          const SizedBox(height: 10),
                          CodexButton(
                            label: 'Reader & Navigation Guide',
                            filled: false,
                            mutedOutline: true,
                            onTap: () =>
                                ref.read(codexTourProvider).startReaderTour(),
                          ),
                          if (user != null && user.canCreateLogs) ...[
                            const SizedBox(height: 8),
                            CodexButton(
                              label: 'Author & Entry Guide',
                              filled: false,
                              onTap: () =>
                                  ref.read(codexTourProvider).startAuthorTour(),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (ref.watch(codexIsWebProvider)) ...[
                      const SizedBox(height: 14),
                      const CodexMobileDownloadCard(),
                    ],
                    if (ref.watch(codexIsStandaloneProvider)) ...[
                      const SizedBox(height: 14),
                      const CodexAppVersionSettingsCard(),
                    ],
                    if (user != null) ...[
                      const SizedBox(height: 14),
                      CodexSectionCard(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Account',
                              style: CodexTypography.button(p.textPrimary),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Display Name',
                                        style: CodexTypography.metadata(
                                          p.textMuted,
                                        ),
                                      ),
                                      Text(
                                        user.displayName,
                                        style: CodexTypography.body(
                                          p.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                CodexIconPillButton(
                                  label: 'Edit',
                                  onTap: () => showEditDisplayNameDialog(
                                    context,
                                    ref,
                                    user,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Divider(color: p.border, height: 1),
                            const SizedBox(height: 10),
                            Text(
                              'Email',
                              style: CodexTypography.metadata(p.textMuted),
                            ),
                            Text(
                              user.email.isEmpty ? 'Unavailable' : user.email,
                              style: CodexTypography.body(p.textPrimary),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (user != null && user.role.isAdmin) ...[
                      const SizedBox(height: 14),
                      CodexSectionCard(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'GitHub Relic Repository Config',
                              style: CodexTypography.button(p.accent),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Shared exclusively with Admins & Super Admin via Firestore (admin_secrets/github).',
                              style: CodexTypography.metadata(p.textMuted),
                            ),
                            const SizedBox(height: 10),
                            if (user.role.isAdmin) ...[
                              TextField(
                                controller: _ownerCtrl,
                                style: CodexTypography.body(p.textPrimary),
                                decoration: const InputDecoration(
                                  hintText: 'GitHub Owner',
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _repoCtrl,
                                style: CodexTypography.body(p.textPrimary),
                                decoration: const InputDecoration(
                                  hintText: 'Repository Name',
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _branchCtrl,
                                style: CodexTypography.body(p.textPrimary),
                                decoration: const InputDecoration(
                                  hintText: 'Branch (main)',
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _patCtrl,
                                obscureText: true,
                                style: CodexTypography.body(p.textPrimary),
                                decoration: const InputDecoration(
                                  hintText: 'Fine-grained PAT (contents:write)',
                                ),
                              ),
                              const SizedBox(height: 10),
                              CodexButton(
                                label: _savingGithub
                                    ? 'Saving Global Config...'
                                    : 'Save Global GitHub Config',
                                filled: false,
                                onTap: _savingGithub ? null : _saveGithubConfig,
                              ),
                            ] else ...[
                              Text(
                                _loadedGithubCfg?.isConfigured == true
                                    ? '${_loadedGithubCfg!.owner}/${_loadedGithubCfg!.repo} (${_loadedGithubCfg!.normalizedBranch})'
                                    : 'No global repository configured yet.',
                                style: CodexTypography.body(p.textPrimary),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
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
