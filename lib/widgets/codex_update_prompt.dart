import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/codex_theme.dart';
import '../core/theme/codex_tokens.dart';
import '../providers/codex_providers.dart';
import '../services/app_update_service.dart';
import 'codex_ambient_shell.dart';
import 'codex_components.dart';

Future<void> _runDirectUpdateDownload(
  BuildContext context,
  CodexAppUpdateController controller,
) async {
  final result = await controller.downloadAndInstall();
  if (!context.mounted || result == null) return;
  if (result.errorMessage case final err?) {
    showCodexToast(context, err);
  } else if (result.outcome == CodexUpdateInstallOutcome.installerLaunched) {
    showCodexToast(
      context,
      'Update ready — confirm installation on your device.',
    );
  } else {
    showCodexToast(context, 'Opening Codex Catalogue release download…');
  }
}

/// Displays the front update dialog for standalone builds when a newer
/// GitHub release is available, allowing one-tap in-app download & install.
Future<void> showCodexAppUpdateDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (_) => const CodexAppUpdateDialog(),
  );
}

class CodexAppUpdateDialog extends ConsumerWidget {
  const CodexAppUpdateDialog({super.key});

  String _formatBytes(int bytes) {
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    final kb = bytes / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.codex;
    final state = ref.watch(codexAppUpdateProvider);
    final release = state.availableRelease;
    if (release == null) {
      return const SizedBox.shrink();
    }

    final controller = ref.read(codexAppUpdateProvider.notifier);
    final progressPct = state.downloadProgress != null
        ? '${(state.downloadProgress! * 100).round()}%'
        : null;

    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.accent.withValues(alpha: 0.65)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: p.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: p.accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Icon(
                      Icons.system_update_alt_rounded,
                      size: 20,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'NEW CODEX UPDATE',
                          style: CodexTypography.badge(p.accent),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          release.title,
                          style: CodexTypography.dossierTitle(p.textPrimary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _VersionPill(
                    label: 'Installed ${state.installedVersion.displayLabel}',
                    color: p.textMuted,
                    borderColor: p.border,
                  ),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: p.accent,
                  ),
                  _VersionPill(
                    label: release.version.displayLabel,
                    color: p.accent,
                    borderColor: p.accent.withValues(alpha: 0.5),
                  ),
                  if (release.formattedSize case final sizeLabel?)
                    _VersionPill(
                      label: sizeLabel,
                      color: p.textPrimary,
                      borderColor: p.border,
                    ),
                ],
              ),
              if (release.notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  constraints: const BoxConstraints(maxHeight: 150),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.pillSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.border),
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      release.notes,
                      style: CodexTypography.metadata(p.textPrimary),
                    ),
                  ),
                ),
              ],
              if (state.downloading) ...[
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      progressPct == null
                          ? 'Downloading update…'
                          : 'Downloading update ($progressPct)',
                      style: CodexTypography.metadata(p.accent),
                    ),
                    if (state.receivedBytes > 0)
                      Text(
                        state.totalBytes != null
                            ? '${_formatBytes(state.receivedBytes)} / ${_formatBytes(state.totalBytes!)}'
                            : _formatBytes(state.receivedBytes),
                        style: CodexTypography.metadata(p.textMuted),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: state.downloadProgress,
                    minHeight: 6,
                    backgroundColor: p.pillSurface,
                    valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                  ),
                ),
              ],
              if (state.lastOutcome ==
                  CodexUpdateInstallOutcome.installerLaunched) ...[
                const SizedBox(height: 12),
                Text(
                  'Package downloaded — confirm installation on your device prompt.',
                  style: CodexTypography.metadata(p.accent),
                ),
              ],
              if (state.errorMessage case final err?) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.danger.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.danger.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    err,
                    style: CodexTypography.metadata(p.danger),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (state.errorMessage != null) ...[
                CodexButton(
                  label: 'Open Release Page',
                  filled: false,
                  onTap: () => controller.openReleasePage(),
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: CodexButton(
                      label: 'Later',
                      filled: false,
                      onTap: () {
                        controller.dismissFrontPrompt();
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: CodexButton(
                      label: state.downloading
                          ? 'Downloading…'
                          : '⇩ Download & Update',
                      onTap: state.downloading
                          ? null
                          : () => controller.downloadAndInstall(),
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

class _VersionPill extends StatelessWidget {
  const _VersionPill({
    required this.label,
    required this.color,
    required this.borderColor,
  });

  final String label;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: borderColor),
      ),
      child: Text(label, style: CodexTypography.badge(color)),
    );
  }
}

/// Prominent front banner rendered on standalone Dashboard & Landing screens
/// whenever a newer release is detected so users can download directly.
class CodexAppUpdateBanner extends ConsumerWidget {
  const CodexAppUpdateBanner({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(codexIsStandaloneProvider)) {
      return const SizedBox.shrink();
    }
    final state = ref.watch(codexAppUpdateProvider);
    final release = state.availableRelease;
    if (release == null) {
      return const SizedBox.shrink();
    }

    final p = context.codex;
    final controller = ref.read(codexAppUpdateProvider.notifier);

    return CodexSectionCard(
      padding: EdgeInsets.all(compact ? 12 : 14),
      showGlow: false,
      borderColor: p.accent.withValues(alpha: 0.55),
      child: LayoutBuilder(
        builder: (context, box) {
          final isNarrow = box.maxWidth < 460;
          final pct = state.downloadProgress != null
              ? ' ${(state.downloadProgress! * 100).round()}%'
              : '';
          final subtitle = state.downloading
              ? 'Downloading ${release.tagName}$pct…'
              : 'Installed ${state.installedVersion.displayLabel} · '
                    'New ${release.version.displayLabel} ready'
                    '${release.formattedSize != null ? ' (${release.formattedSize})' : ''}';

          final info = Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: p.accent.withValues(alpha: 0.4)),
                ),
                child: Icon(
                  Icons.system_update_alt_rounded,
                  size: 18,
                  color: p.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Update Available (${release.version.displayLabel})',
                      style: CodexTypography.button(p.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          );

          final actions = Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              CodexIconPillButton(
                label: 'Details',
                onTap: () => showCodexAppUpdateDialog(context),
              ),
              CodexIconPillButton(
                label: state.downloading
                    ? 'Downloading…'
                    : '⇩ Download Update',
                active: !state.downloading,
                onTap: () {
                  if (!state.downloading) {
                    _runDirectUpdateDownload(context, controller);
                  }
                },
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: actions),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 10),
              actions,
            ],
          );
        },
      ),
    );
  }
}

/// Standalone-only card inside Sanctum Settings showing the installed build
/// version, manual update check button, and one-tap APK update CTA.
class CodexAppVersionSettingsCard extends ConsumerWidget {
  const CodexAppVersionSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(codexIsStandaloneProvider)) {
      return const SizedBox.shrink();
    }
    final state = ref.watch(codexAppUpdateProvider);
    final release = state.availableRelease;
    final p = context.codex;
    final controller = ref.read(codexAppUpdateProvider.notifier);

    final statusText = state.checking
        ? 'Checking GitHub Releases…'
        : release != null
        ? 'New release ${release.version.displayLabel} available'
        : state.hasChecked
        ? 'Up to date (${state.installedVersion.displayLabel})'
        : 'Current version: ${state.installedVersion.displayLabel}';

    return CodexSectionCard(
      padding: const EdgeInsets.all(15),
      showGlow: false,
      borderColor: release != null
          ? p.accent.withValues(alpha: 0.45)
          : p.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.system_update_alt_rounded,
                size: 18,
                color: release != null ? p.accent : p.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Standalone App Updates',
                  style: CodexTypography.button(p.textPrimary),
                ),
              ),
              Text(
                state.installedVersion.displayLabel,
                style: CodexTypography.badge(p.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            statusText,
            style: CodexTypography.metadata(
              release != null ? p.accent : p.textMuted,
            ),
          ),
          if (state.errorMessage case final err?) ...[
            const SizedBox(height: 6),
            Text(err, style: CodexTypography.metadata(p.danger)),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: CodexButton(
                  label: state.checking ? 'Checking…' : 'Check for Updates',
                  filled: false,
                  onTap: state.checking
                      ? null
                      : () async {
                          await controller.checkForUpdate(manual: true);
                          if (!context.mounted) return;
                          final updated = ref.read(codexAppUpdateProvider);
                          if (updated.availableRelease != null) {
                            await showCodexAppUpdateDialog(context);
                          } else if (updated.errorMessage == null) {
                            showCodexToast(
                              context,
                              'Codex Catalogue is up to date '
                              '(${updated.installedVersion.displayLabel}).',
                            );
                          }
                        },
                ),
              ),
              if (release != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: CodexButton(
                    label: state.downloading
                        ? 'Downloading…'
                        : '⇩ Download ${release.version.displayLabel}',
                    onTap: state.downloading
                        ? null
                        : () => _runDirectUpdateDownload(context, controller),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
