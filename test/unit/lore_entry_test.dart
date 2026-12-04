import 'package:codex_catalouge/core/theme/codex_tokens.dart';
import 'package:codex_catalouge/models/app_user.dart';
import 'package:codex_catalouge/models/artifact.dart';
import 'package:codex_catalouge/models/hierarchy_roster_entry.dart';
import 'package:codex_catalouge/models/lore_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ArchiveDivision & LoreEntry', () {
    test('maps each division to expected label, glyph, and collection', () {
      expect(ArchiveDivision.artifacts.label, 'Artifacts');
      expect(ArchiveDivision.artifacts.firestoreCollection, isNull);
      expect(ArchiveDivision.realms.label, 'Realm');
      expect(ArchiveDivision.realms.firestoreCollection, 'realms');
      expect(ArchiveDivision.groupsOfInterest.label, 'Group of Interest');
      expect(
        ArchiveDivision.groupsOfInterest.firestoreCollection,
        'groups_of_interest',
      );
      expect(ArchiveDivision.entities.label, 'Entities');
      expect(ArchiveDivision.entities.firestoreCollection, 'entities');
    });

    test('serializes and deserializes LoreEntry via toMap / fromMap', () {
      final original = LoreEntry(
        id: 'rlm_099',
        division: ArchiveDivision.realms,
        entryCode: 'RLM-099',
        title: 'The Clockwork Vault',
        classification: 'Fractured',
        originOrDomain: 'Sub-Veil IV',
        summary: 'A gear-driven subterranean sanctuary.',
        dossierContent: 'Full log text here.',
        attributes: const {
          'Planar Stability': 'Moderate',
          'Governing Force': 'Pendulum Inertia',
        },
        status: ArtifactStatus.approved,
        isOfficialCanon: true,
        updatedAt: DateTime(2026, 4, 1),
      );

      final map = original.toMap();
      final decoded = LoreEntry.fromMap(
        'rlm_099',
        ArchiveDivision.realms,
        map,
      );

      expect(decoded.id, 'rlm_099');
      expect(decoded.division, ArchiveDivision.realms);
      expect(decoded.entryCode, 'RLM-099');
      expect(decoded.title, 'The Clockwork Vault');
      expect(decoded.classification, 'Fractured');
      expect(decoded.originOrDomain, 'Sub-Veil IV');
      expect(decoded.summary, 'A gear-driven subterranean sanctuary.');
      expect(decoded.dossierContent, 'Full log text here.');
      expect(decoded.attributes['Planar Stability'], 'Moderate');
      expect(decoded.status, ArtifactStatus.approved);
      expect(decoded.isOfficialCanon, isTrue);
      expect(decoded.isSeedEntry, isFalse);
    });

    test(
      'formats 4-digit division codes from 0001, reserves 0000, and re-indexes on retraction',
      () {
        LoreEntry buildEntry(
          ArchiveDivision division,
          String id,
          int num,
        ) => LoreEntry(
          id: id,
          division: division,
          entryNumber: num,
          entryCode: division.formatNumberCode(num),
          title: 'Dossier $id',
          classification: 'Fractured',
          originOrDomain: 'Outer Veil',
          summary: 'Summary',
          dossierContent: 'Body',
          status: ArtifactStatus.approved,
          updatedAt: DateTime(2026),
        );

        expect(ArchiveDivision.realms.formatNumberCode(0), 'RLM-0000');
        expect(ArchiveDivision.realms.formatNumberCode(1), 'RLM-0001');
        expect(ArchiveDivision.groupsOfInterest.formatNumberCode(2), 'GOI-0002');
        expect(ArchiveDivision.entities.formatNumberCode(12), 'ENT-0012');

        for (final division in const [
          ArchiveDivision.realms,
          ArchiveDivision.groupsOfInterest,
          ArchiveDivision.entities,
        ]) {
          expect(LoreEntry.nextIncrementalNumber(const []), 1);
          expect(
            LoreEntry.nextIncrementalNumber([buildEntry(division, 'lore', 0)]),
            1,
          );
          expect(
            LoreEntry.nextIncrementalNumber([
              buildEntry(division, 'lore', 0),
              buildEntry(division, 'e1', 1),
              buildEntry(division, 'e2', 2),
            ]),
            3,
          );

          final reindex = LoreEntry.computeApprovedReindex([
            buildEntry(division, 'lore', 0),
            buildEntry(division, 'e1', 1),
            buildEntry(division, 'e3', 3),
          ]);
          expect(reindex, {'e3': 2});
          expect(reindex.containsKey('lore'), isFalse);
        }
      },
    );

    test(
      'LoreEntry serializes memorandums and overlays pendingRevision cleanly',
      () {
        final base = LoreEntry(
          id: 'rlm_live',
          division: ArchiveDivision.realms,
          entryNumber: 1,
          entryCode: 'RLM-0001',
          title: 'Ash Meridian',
          classification: 'Stable',
          originOrDomain: 'Outer Rim',
          summary: 'Original summary.',
          dossierContent: 'Original dossier.',
          memorandums: const ['Surveyor report #1'],
          status: ArtifactStatus.approved,
          updatedAt: DateTime(2026),
        );
        final staged = base.copyWith(
          hasPendingRevision: true,
          pendingRevision: base
              .copyWith(
                summary: 'Expanded perimeter recorded.',
                memorandums: const [
                  'Surveyor report #1',
                  'The Sages expanded safe corridor boundaries.',
                ],
              )
              .toRevisionPayload(),
        );

        final decoded = LoreEntry.fromMap(
          'rlm_live',
          ArchiveDivision.realms,
          staged.toMap(),
        );
        expect(decoded.summary, 'Original summary.');
        expect(decoded.hasPendingRevision, isTrue);

        final merged = decoded.withPendingRevision();
        expect(merged.entryCode, 'RLM-0001');
        expect(merged.summary, 'Expanded perimeter recorded.');
        expect(merged.memorandums, hasLength(2));
      },
    );

    test(
      'LoreEntry supports dynamic classification colors, custom attributeOrder, hiddenFields, and loreSectionOrder',
      () {
        final realm = LoreEntry(
          id: 'rlm_custom',
          division: ArchiveDivision.realms,
          entryNumber: 7,
          entryCode: 'RLM-0007',
          title: 'Spiral Observatory',
          classification: '???',
          originOrDomain: 'Layer Omega',
          summary: '[fx=glow]Astral beacon[/fx]',
          dossierContent: 'Deep logs.',
          attributes: const {
            'Temporal Drift': 'High',
            'Planar Stability': 'Locked',
            'Hidden Metric': 'Secret',
          },
          attributeOrder: const [
            'Temporal Drift',
            'Hidden Metric',
            'Planar Stability',
          ],
          hiddenFields: const {'Hidden Metric', LoreEntry.originFieldKey},
          loreSectionOrder: const [
            ArchiveDivision.loreSectionDossier,
            ArchiveDivision.loreSectionSummary,
          ],
          sectionTitles: const {
            LoreEntry.originFieldKey: 'Astral Axis',
            LoreEntry.summarySectionKey: 'ORACLE BRIEF',
            LoreEntry.dossierSectionKey: 'STAR CHART',
          },
          updatedAt: DateTime(2026),
        );

        expect(realm.classificationColor, ArchiveDivision.realms.accentColor);
        expect(
          ArchiveDivision.groupsOfInterest.classificationColor('Allied/Covert'),
          AnomalyClass.beneficial.color,
        );
        expect(realm.resolvedOriginLabel, 'Astral Axis');
        expect(realm.resolvedSummaryTitle, 'ORACLE BRIEF');
        expect(realm.resolvedDossierTitle, 'STAR CHART');
        expect(realm.isFieldHidden(LoreEntry.originFieldKey), isTrue);
        expect(realm.orderedAttributeKeys, const [
          'Temporal Drift',
          'Planar Stability',
        ]);

        final roundtrip = LoreEntry.fromMap(
          'rlm_custom',
          ArchiveDivision.realms,
          realm.toMap(),
        );
        expect(roundtrip.classification, '???');
        expect(roundtrip.attributeOrder, realm.attributeOrder);
        expect(roundtrip.hiddenFields, realm.hiddenFields);
        expect(roundtrip.loreSectionOrder, realm.loreSectionOrder);
        expect(roundtrip.orderedAttributeKeys, const [
          'Temporal Drift',
          'Planar Stability',
        ]);
      },
    );
  });

  group('AppUser dynamic level, cap, and Super Admin masking', () {
    test('natural TP progression caps readers at Level 3 with 4+2 branches and unlocks 4 & 5', () {
      AppUser userAt(
        int tp, {
        UserRole role = UserRole.reader,
        int? assignedLevel,
        String? vanguardBranch,
        String? authorBranch,
      }) => AppUser(
        uid: 'u1',
        displayName: 'Seeker',
        email: 's@codex.org',
        role: role,
        truthPoints: tp,
        assignedLevel: assignedLevel,
        vanguardBranch: vanguardBranch,
        authorBranch: authorBranch,
        createdAt: DateTime(2026),
      );

      expect(userAt(0).hierarchyLevel, 1);
      expect(userAt(0).rankTitle, 'The Seeker');
      expect(userAt(0).availableBranches, isEmpty);
      expect(userAt(0).hasPendingBranchChoice, isFalse);
      expect(userAt(0).assignedTarotRoleId, 'seeker');

      // Level 2 unlocks at 25 TP with 4 Vanguard paths awaiting permanent choice
      final lv2Default = userAt(25);
      expect(lv2Default.hierarchyLevel, 2);
      expect(lv2Default.rankTitle, 'The Vanguard');
      expect(lv2Default.activeBranch, isNull);
      expect(lv2Default.hasPendingBranchChoice, isTrue);
      expect(lv2Default.assignedTarotRoleId, isNull);
      expect(lv2Default.canSelectTarotRole('architect'), isTrue);
      expect(lv2Default.canSelectTarotRole('seer'), isFalse);
      expect(lv2Default.availableBranches, const [
        'The Adventurer',
        'The Enforcer',
        'The Architect',
        'The Observer',
      ]);
      final lv2Assigned = userAt(40, vanguardBranch: 'The Architect');
      expect(lv2Assigned.rankTitle, 'The Architect');
      expect(lv2Assigned.activeBranch, 'The Architect');
      expect(lv2Assigned.hasPendingBranchChoice, isFalse);
      expect(lv2Assigned.assignedTarotRoleId, 'architect');
      expect(lv2Assigned.canSelectTarotRole('enforcer'), isFalse);

      // Level 3 unlocks at 100 TP (or Author role) with 2 Scholar paths awaiting choice
      final lv3Default = userAt(100);
      expect(lv3Default.hierarchyLevel, 3);
      expect(lv3Default.rankTitle, 'The Scholar');
      expect(lv3Default.activeBranch, isNull);
      expect(lv3Default.hasPendingBranchChoice, isTrue);
      expect(lv3Default.assignedTarotRoleId, isNull);
      expect(lv3Default.canSelectTarotRole('sage'), isTrue);
      expect(lv3Default.canSelectTarotRole('adventurer'), isFalse);
      expect(lv3Default.availableBranches, const ['The Seer', 'The Sage']);
      final lv3Assigned = userAt(100, authorBranch: 'The Sage');
      expect(lv3Assigned.rankTitle, 'The Sage');
      expect(lv3Assigned.hasPendingBranchChoice, isFalse);
      expect(lv3Assigned.assignedTarotRoleId, 'sage');
      expect(
        userAt(0, role: UserRole.author, authorBranch: 'The Sage').rankTitle,
        'The Sage',
      );

      // High TP alone still caps at Level 3.
      expect(userAt(250).hierarchyLevel, 3);
      expect(userAt(250).rankTitle, 'The Scholar');
      expect(userAt(500).hierarchyLevel, 3);
      expect(userAt(500).rankTitle, 'The Scholar');

      // Level 4 (The Inquisitor) & Level 5 (The Overseer) only unlock via role/assignedLevel.
      expect(userAt(250, assignedLevel: 4).hierarchyLevel, 4);
      expect(userAt(250, assignedLevel: 4).rankTitle, 'The Inquisitor');
      expect(userAt(250, assignedLevel: 4).assignedTarotRoleId, 'inquisitor');
      expect(userAt(500, assignedLevel: 5).hierarchyLevel, 5);
      expect(userAt(500, assignedLevel: 5).rankTitle, 'The Overseer');
      expect(userAt(500, assignedLevel: 5).assignedTarotRoleId, 'overseer');
    });

    test('masks secretive superAdmin title while enforcing Admin/SuperAdmin assignment caps', () {
      final superAdmin = AppUser.fromMap('u_super', {
        'displayName': 'Shadow_Zero',
        'email': 'root@codex.org',
        'role': 'SUPER_ADMIN',
        'inUniverseRole': 'The Puppeteer',
        'truthPoints': 0,
      });

      expect(superAdmin.role, UserRole.superAdmin);
      expect(superAdmin.role.secretTitle, 'The Puppeteer');
      expect(superAdmin.role.isSuperAdmin, isTrue);
      expect(superAdmin.role.isAdmin, isTrue);
      expect(superAdmin.hierarchyLevel, 5);
      expect(superAdmin.rankTitle, 'The Overseer');
      expect(superAdmin.inUniverseRole, 'The Overseer');

      final promotedAdmin = AppUser.fromMap('u_admin', {
        'displayName': 'ThirdTempest',
        'email': 'admin@codex.org',
        'role': 'ADMIN',
        'inUniverseRole': 'The Seeker',
        'truthPoints': 0,
      });

      expect(promotedAdmin.hierarchyLevel, 5);
      expect(promotedAdmin.rankTitle, 'The Overseer');
      expect(promotedAdmin.canAssignLevel(4), isTrue);
      expect(promotedAdmin.canAssignLevel(5), isFalse);
      expect(promotedAdmin.canAssignRole(UserRole.moderator), isTrue);
      expect(promotedAdmin.canAssignRole(UserRole.admin), isFalse);

      expect(superAdmin.canAssignLevel(4), isTrue);
      expect(superAdmin.canAssignLevel(5), isTrue);
      expect(superAdmin.canAssignRole(UserRole.admin), isTrue);

      final superRoster = HierarchyRosterEntry.fromAppUser(superAdmin);
      expect(superRoster.rankTitle, 'The Overseer');
      expect(superRoster.assignedRoleId, 'overseer');
      expect(superRoster.toFirestoreMap().containsKey('email'), isFalse);

      final archRoster = HierarchyRosterEntry.fromAppUser(
        AppUser(
          uid: 'u_arch',
          displayName: 'Kael',
          email: 'kael@codex.org',
          truthPoints: 42,
          vanguardBranch: 'The Architect',
          createdAt: DateTime(2026),
        ),
      );
      expect(archRoster.assignedRoleId, 'architect');
      expect(archRoster.rankTitle, 'The Architect');
      expect(archRoster.truthPoints, 42);

      final modLv5 = AppUser.fromMap('u_mod', {
        'displayName': 'Mod_5',
        'email': 'mod@codex.org',
        'role': 'MODERATOR',
        'inUniverseRole': 'The Inquisitor',
        'assignedLevel': 5,
        'truthPoints': 520,
      });
      expect(modLv5.hierarchyLevel, 5);
      expect(modLv5.rankTitle, 'The Overseer');
      expect(modLv5.canAssignLevel(4), isFalse);
      expect(superAdmin.canAssignRole(UserRole.superAdmin), isFalse);
    });
  });
}
