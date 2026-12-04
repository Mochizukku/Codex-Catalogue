import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/codex_theme.dart';
import '../../core/theme/codex_tokens.dart';
import '../../models/app_user.dart';
import '../../providers/codex_providers.dart';
import '../../widgets/codex_ambient_shell.dart';
import '../../widgets/codex_tutorial_dialog.dart';
import 'about_role_data.dart';
import 'about_role_detail_screen.dart';
import 'widgets/about_tarot_card.dart';

/// Editorial lore overview and interactive tarot role hierarchy screen
/// implementing Figma frame `48 / Dashboard — About Us` (node `125:909`).
class AboutUsScreen extends ConsumerWidget {
  const AboutUsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.codex;
    final userAsync = ref.watch(currentUserProvider);
    final user = userAsync.hasError ? null : userAsync.valueOrNull;
    final assignedRoleId = user?.assignedTarotRoleId;
    final mutedCopy = p.mode == CodexThemeMode.dark
        ? const Color(0xFFB8AB8C)
        : p.textMuted;

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: p.surface,
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Text(
              'DASHBOARD  /  ABOUT US',
              style: CodexTypography.badge(p.accent).copyWith(
                fontSize: 10,
                height: 1.55,
                letterSpacing: 1.2,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _AboutIntroduction(p: p),
                const SizedBox(height: 20),
                _OurHistoryBlock(p: p),
                const SizedBox(height: 20),
                _OurGoalCard(p: p),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _HierarchyIntroduction(
                  key: ref.read(codexTourProvider).aboutUsHierarchyKey,
                  p: p,
                  mutedCopy: mutedCopy,
                ),
                if (user != null) ...[
                  const SizedBox(height: 16),
                  _HierarchyStandingBanner(user: user),
                ],
                for (final tier in kAboutHierarchyTiers) ...[
                  SizedBox(height: tier.centeredHeading ? 38 : 26),
                  _HierarchyTierSection(
                    tier: tier,
                    mutedCopy: mutedCopy,
                    assignedRoleId: assignedRoleId,
                    isPendingTier: user != null &&
                        user.hasPendingBranchChoice &&
                        ((tier.heading == 'LEVEL 2' &&
                                user.hierarchyLevel == 2) ||
                            (tier.heading == 'LEVEL 3' &&
                                user.hierarchyLevel == 3)),
                    isSelectableRole: (role) =>
                        user?.canSelectTarotRole(role.id) ?? false,
                    onSelectRole: (role) => openAboutRoleDetail(context, role),
                  ),
                ],
              ],
            ),
          ),
          Container(
            color: p.surface,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            child: Column(
              children: [
                Text(
                  'Codex Catalogue',
                  textAlign: TextAlign.center,
                  style: CodexTypography.dossierTitle(p.accent).copyWith(
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'The archive remembers.',
                  textAlign: TextAlign.center,
                  style: CodexTypography.metadata(mutedCopy).copyWith(
                    fontSize: 11,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutIntroduction extends StatelessWidget {
  const _AboutIntroduction({required this.p});

  final CodexPalette p;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'THE LIVING ARCHIVE',
          style: CodexTypography.badge(p.accent).copyWith(
            fontSize: 10,
            height: 1.55,
            letterSpacing: 1.6,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'About Us',
          style: CodexTypography.screenTitle(p.textPrimary).copyWith(
            fontSize: 27,
            height: 1.55,
            letterSpacing: 0,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Codex Catalogue',
          style: CodexTypography.dossierTitle(p.accent).copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w400,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Every artifact has a story.\nEvery keeper has a purpose.',
          style: CodexTypography.body(p.textPrimary).copyWith(
            fontSize: 14,
            height: 1.55,
          ),
        ),
      ],
    );
  }
}

class _OurHistoryBlock extends StatelessWidget {
  const _OurHistoryBlock({required this.p});

  final CodexPalette p;

  @override
  Widget build(BuildContext context) {
    final bodyStyle = CodexTypography.body(p.textPrimary).copyWith(
      fontSize: 13,
      height: 1.55,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '01  /  Our history',
          style: CodexTypography.dossierTitle(p.textPrimary).copyWith(
            fontSize: 17,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'About the Codex Catalogue',
          style: CodexTypography.screenTitle(p.textPrimary).copyWith(
            fontSize: 22,
            height: 1.4,
            letterSpacing: 0,
          ),
        ),
        const SizedBox(height: 12),
        _HistorySubsection(
          title: 'Our Origin & Mandate',
          body:
              'Founded roughly 350,000 years ago, long before recorded history, the Codex Catalogue is an ancient order bound to a single purpose: to find, collect, and isolate phenomena where reality meets the supernatural—both extraordinary wonders and dangers far beyond human understanding.',
          accent: p.accent,
          bodyStyle: bodyStyle,
        ),
        const SizedBox(height: 12),
        _HistorySubsection(
          title: 'What We Discover & Gather',
          body:
              'We track down supernatural Artifacts that break the laws of nature—from a single pill able to cure any illness, to relics of pure nothingness, to cataclysmic devices capable of unmaking realities and shattering cosmic planes that even the gods fear. We carry out the same relentless search for anomalous Realms and Entities across the hidden edges of existence, sealing them away from human society to prevent mass devastation and total extinction.',
          accent: p.accent,
          bodyStyle: bodyStyle,
        ),
        const SizedBox(height: 12),
        _HistorySubsection(
          title: 'Secrecy & Vigilance',
          body:
              'To protect the fragile veil of everyday life, the Codex Catalogue works in total secrecy and does whatever the mission demands—even actions the outside world would call unforgivable. Across every era, our agents gather intelligence and keep a constant watch over rival Groups of Interest whose goals threaten our work.',
          accent: p.accent,
          bodyStyle: bodyStyle,
        ),
      ],
    );
  }
}

class _HistorySubsection extends StatelessWidget {
  const _HistorySubsection({
    required this.title,
    required this.body,
    required this.accent,
    required this.bodyStyle,
  });

  final String title;
  final String body;
  final Color accent;
  final TextStyle bodyStyle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: CodexTypography.dossierTitle(accent).copyWith(
            fontSize: 13.5,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 4),
        Text(body, style: bodyStyle),
      ],
    );
  }
}

class _OurGoalCard extends StatelessWidget {
  const _OurGoalCard({required this.p});

  final CodexPalette p;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Our goal',
            style: CodexTypography.dossierTitle(p.accent).copyWith(
              fontSize: 16,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Discover the unknown. Preserve its story. Share knowledge responsibly so that no relic, warning, or wonder is forgotten.',
            style: CodexTypography.body(p.textPrimary).copyWith(
              fontSize: 13,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

class _HierarchyIntroduction extends StatelessWidget {
  const _HierarchyIntroduction({
    super.key,
    required this.p,
    required this.mutedCopy,
  });

  final CodexPalette p;
  final Color mutedCopy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '02  /  Category',
          style: CodexTypography.dossierTitle(p.textPrimary).copyWith(
            fontSize: 17,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Hierarchy Role',
          style: CodexTypography.screenTitle(p.textPrimary).copyWith(
            fontSize: 23,
            height: 1.45,
            letterSpacing: 0,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Five levels. Many callings. One shared duty to the archive.',
          style: CodexTypography.body(mutedCopy).copyWith(
            fontSize: 13,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

class _HierarchyStandingBanner extends StatelessWidget {
  const _HierarchyStandingBanner({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;
    final pending = user.hasPendingBranchChoice;
    final level = user.hierarchyLevel;

    if (pending) {
      final tierName = level == 3 ? 'THE SCHOLAR' : 'THE VANGUARD';
      final body = level == 3
          ? 'You have unlocked Level 3. Choose one permanent Scholar path below—Seer or Sage. Tap either card to inspect its calling and seal your choice. Once chosen, it cannot be changed.'
          : 'You have unlocked Level 2. Choose one permanent Vanguard path below—Adventurer, Enforcer, Architect, or Observer. Tap any card to inspect its calling and seal your choice. Once chosen, it cannot be changed.';
      return CodexSectionCard(
        padding: const EdgeInsets.all(14),
        borderColor: p.accent.withValues(alpha: 0.85),
        glowColor: p.accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, size: 16, color: p.accent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'CALLING AWAITS · LEVEL $level $tierName',
                    style: CodexTypography.badge(p.accent).copyWith(
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Current standing: ${user.rankTitle} (Unassigned)',
              style: CodexTypography.button(p.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(body, style: CodexTypography.body(p.textMuted)),
          ],
        ),
      );
    }

    return CodexSectionCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      showGlow: false,
      child: Row(
        children: [
          Icon(Icons.verified_outlined, size: 18, color: p.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CURRENTLY ASSIGNED',
                  style: CodexTypography.badge(p.accent).copyWith(
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${user.rankTitle} · Level $level',
                  style: CodexTypography.button(p.textPrimary),
                ),
                if (user.activeBranch != null)
                  Text(
                    'Your Level $level calling is permanently sealed.',
                    style: CodexTypography.metadata(p.textMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HierarchyTierSection extends StatelessWidget {
  const _HierarchyTierSection({
    required this.tier,
    required this.mutedCopy,
    required this.onSelectRole,
    this.assignedRoleId,
    this.isPendingTier = false,
    this.isSelectableRole,
  });

  final AboutHierarchyTier tier;
  final Color mutedCopy;
  final ValueChanged<AboutTarotRoleSpec> onSelectRole;
  final String? assignedRoleId;
  final bool isPendingTier;
  final bool Function(AboutTarotRoleSpec role)? isSelectableRole;

  @override
  Widget build(BuildContext context) {
    final p = context.codex;

    return Column(
      crossAxisAlignment: tier.centeredHeading
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: tier.centeredHeading
              ? WrapAlignment.center
              : WrapAlignment.start,
          children: [
            Text(
              tier.heading,
              textAlign: tier.centeredHeading ? TextAlign.center : TextAlign.start,
              style: CodexTypography.dossierTitle(p.accent).copyWith(
                fontSize: 11,
                height: 1.45,
              ),
            ),
            if (isPendingTier)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.accent.withValues(alpha: 0.75)),
                ),
                child: Text(
                  'CHOOSE ONE BELOW',
                  style: CodexTypography.badge(p.accent).copyWith(
                    fontSize: 9,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
          ],
        ),
        if (tier.subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            tier.subtitle!,
            style: CodexTypography.metadata(mutedCopy).copyWith(
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Center(
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              for (final role in tier.roles)
                AboutTarotCard(
                  role: role,
                  isAssigned: assignedRoleId == role.id,
                  isSelectable: isSelectableRole?.call(role) ?? false,
                  onTap: () => onSelectRole(role),
                ),
            ],
          ),
        ),
        if (tier.footerCaption != null) ...[
          const SizedBox(height: 12),
          Text(
            tier.footerCaption!,
            textAlign: TextAlign.center,
            style: CodexTypography.metadata(mutedCopy).copyWith(
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }
}
