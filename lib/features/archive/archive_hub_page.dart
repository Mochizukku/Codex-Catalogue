import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/lore_entry.dart';
import '../../providers/codex_providers.dart';
import '../../widgets/codex_components.dart';
import '../../widgets/codex_tutorial_dialog.dart';
import '../../widgets/codex_update_prompt.dart';
import '../auth/auth_screen.dart';

class ArchiveHubPage extends ConsumerWidget {
  const ArchiveHubPage({
    super.key,
    this.onShowLanding,
    required this.onOpenDivision,
  });

  final VoidCallback? onShowLanding;
  final ValueChanged<ArchiveDivision> onOpenDivision;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.codex;
    final user = ref.watch(currentUserProvider).valueOrNull;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: onShowLanding,
                child: Image.asset(
                  'assets/images/codexlogo.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.auto_stories, size: 28, color: p.accent),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'GRAND ARCHIVE',
                      style: CodexTypography.screenTitle(p.textPrimary)
                          .copyWith(letterSpacing: 1.5),
                    ),
                    Text(
                      'Select a division of the Codex Catalogue',
                      style: CodexTypography.metadata(p.textMuted),
                    ),
                  ],
                ),
              ),
              CodexIconPillButton(
                label: '? Guide',
                onTap: () => ref.read(codexTourProvider).startReaderTour(),
              ),
              const SizedBox(width: 8),
              if (user == null)
                CodexIconPillButton(
                  label: 'Guest · Sign Up',
                  onTap: () => Navigator.of(context, rootNavigator: true).push(
                    buildCodexSlideRoute(const AuthScreen(initialSignUp: true)),
                  ),
                )
              else
                CodexTruthPointsBadge(truthPoints: user.truthPoints),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const divisions = ArchiveDivision.values;
                final isWide = constraints.maxWidth >= 600;

                return SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (ref.watch(codexIsStandaloneProvider) &&
                          ref.watch(codexAppUpdateProvider).hasUpdate) ...[
                        const CodexAppUpdateBanner(),
                        const SizedBox(height: 14),
                      ],
                      if (isWide) ...[
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _DivisionPortalCard(
                                  key: ref.read(codexTourProvider).artifactsPortalCardKey,
                                  division: divisions[0],
                                  count: ref.watch(
                                    archiveDivisionCountProvider(divisions[0]),
                                  ),
                                  onTap: () {
                                    onOpenDivision(divisions[0]);
                                    ref
                                        .read(codexTourProvider)
                                        .notifyAction(
                                          CodexTourAction.openedArtifacts,
                                        );
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _DivisionPortalCard(
                                  division: divisions[1],
                                  count: ref.watch(
                                    archiveDivisionCountProvider(divisions[1]),
                                  ),
                                  onTap: () => onOpenDivision(divisions[1]),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _DivisionPortalCard(
                                  division: divisions[2],
                                  count: ref.watch(
                                    archiveDivisionCountProvider(divisions[2]),
                                  ),
                                  onTap: () => onOpenDivision(divisions[2]),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _DivisionPortalCard(
                                  division: divisions[3],
                                  count: ref.watch(
                                    archiveDivisionCountProvider(divisions[3]),
                                  ),
                                  onTap: () => onOpenDivision(divisions[3]),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else
                        for (var i = 0; i < divisions.length; i++) ...[
                          _DivisionPortalCard(
                            key: i == 0
                                ? ref.read(codexTourProvider).artifactsPortalCardKey
                                : null,
                            division: divisions[i],
                            count: ref.watch(
                              archiveDivisionCountProvider(divisions[i]),
                            ),
                            onTap: () {
                              onOpenDivision(divisions[i]);
                              if (i == 0) {
                                ref
                                    .read(codexTourProvider)
                                    .notifyAction(
                                      CodexTourAction.openedArtifacts,
                                    );
                              }
                            },
                          ),
                          if (i < divisions.length - 1)
                            const SizedBox(height: 12),
                        ],
                      if (ref.watch(codexIsWebProvider)) ...[
                        const SizedBox(height: 14),
                        const CodexMobileDownloadCard(),
                      ],
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _DivisionPortalCard extends StatefulWidget {
  const _DivisionPortalCard({
    super.key,
    required this.division,
    required this.count,
    required this.onTap,
  });

  final ArchiveDivision division;
  final int? count;
  final VoidCallback onTap;

  @override
  State<_DivisionPortalCard> createState() => _DivisionPortalCardState();
}

class _DivisionPortalCardState extends State<_DivisionPortalCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final div = widget.division;
    final isDark = p.mode == CodexThemeMode.dark;
    final glow = div.accentColor;
    final countText = widget.count == null
        ? 'Syncing...'
        : '${widget.count} ${div.pluralNoun}';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                p.surface.withValues(alpha: isDark ? 0.88 : 0.95),
                Color.lerp(
                  p.surface,
                  glow,
                  _hovered ? 0.14 : 0.06,
                )!.withValues(alpha: isDark ? 0.90 : 0.95),
              ],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _hovered ? Color.lerp(p.border, glow, 0.65)! : p.border,
            ),
            boxShadow: [
              BoxShadow(
                color: glow.withValues(
                  alpha: _hovered ? (isDark ? 0.22 : 0.12) : 0.07,
                ),
                blurRadius: _hovered ? 22 : 12,
                spreadRadius: _hovered ? 0.5 : 0,
              ),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4,
                  decoration: BoxDecoration(
                    color: glow,
                    boxShadow: [
                      BoxShadow(
                        color: glow.withValues(alpha: 0.6),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: glow.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: glow.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                div.glyph,
                                style: TextStyle(fontSize: 18, color: glow),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: p.pillSurface.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: p.border),
                              ),
                              child: Text(
                                countText,
                                style: CodexTypography.badge(p.textMuted),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          div.label,
                          style: CodexTypography.cardTitle(p.textPrimary)
                              .copyWith(fontSize: 21),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          div.subtitle,
                          style: CodexTypography.body(p.textMuted),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              'Explore ›',
                              style: CodexTypography.chip(
                                _hovered ? glow : p.accent,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
