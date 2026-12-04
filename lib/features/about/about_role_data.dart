import 'package:flutter/foundation.dart';

/// Positioned SVG layer inside a square tarot illustration frame.
@immutable
class AboutTarotLayer {
  const AboutTarotLayer(
    this.assetPath, {
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
    this.left = 0,
    this.parallaxScale = 0.0,
  });

  final String assetPath;
  final double top;
  final double right;
  final double bottom;
  final double left;

  /// Subtle extra zoom factor applied when the illustration expands/animates.
  final double parallaxScale;
}

/// Complete specification for a single hierarchy tarot card and its detail view.
@immutable
class AboutTarotRoleSpec {
  const AboutTarotRoleSpec({
    required this.id,
    required this.numeral,
    required this.title,
    required this.levelLabel,
    required this.tierSubtitle,
    required this.standingSummary,
    required this.unlockRequirement,
    required this.loreDescription,
    required this.duties,
    required this.layers,
    this.isMystery = false,
  });

  final String id;
  final String numeral;
  final String title;
  final String levelLabel;
  final String tierSubtitle;
  final String standingSummary;
  final String unlockRequirement;
  final String loreDescription;
  final List<String> duties;
  final List<AboutTarotLayer> layers;
  final bool isMystery;
}

/// Grouping of tarot roles under a single hierarchy tier heading.
@immutable
class AboutHierarchyTier {
  const AboutHierarchyTier({
    required this.heading,
    this.subtitle,
    this.footerCaption,
    this.centeredHeading = false,
    required this.roles,
  });

  final String heading;
  final String? subtitle;
  final String? footerCaption;
  final bool centeredHeading;
  final List<AboutTarotRoleSpec> roles;
}

const _p = 'assets/images/about_tarot';

const kAboutHierarchyTiers = <AboutHierarchyTier>[
  AboutHierarchyTier(
    heading: 'LEVEL 1',
    subtitle: 'The beginning of every journey',
    roles: [
      AboutTarotRoleSpec(
        id: 'seeker',
        numeral: 'I',
        title: 'Seeker',
        levelLabel: 'LEVEL 1 · INITIATE',
        tierSubtitle: 'The beginning of every journey',
        standingSummary: 'Reader Standing · 0–24 Truth Points',
        unlockRequirement: 'Granted upon receiving The Mark of Codex Catalogue.',
        loreDescription:
            'Every keeper enters the Grand Archive with a lantern and an unanswered question. Seekers walk the outer halls first—reading recovered dossiers, studying anomalies, and learning the weight of what is remembered.',
        duties: [
          'Explore approved dossiers across Artifacts, Realms, Groups of Interest, and Entities.',
          'Open new logs (+2 TP), read records to the end (+4 TP), and cast ratings (+2 TP).',
          'Reach 25 Truth Points to awaken Level 2 Vanguard initiation.',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_standard.svg'),
          AboutTarotLayer(
            '$_p/seeker_arched_frame.svg',
            top: 0.0303,
            right: 0.0530,
            bottom: 0.0833,
            left: 0.0530,
          ),
          AboutTarotLayer(
            '$_p/seeker_moon_and_stars.svg',
            top: 0.1380,
            right: 0.1970,
            bottom: 0.4114,
            left: 0.1894,
            parallaxScale: 0.04,
          ),
          AboutTarotLayer(
            '$_p/seeker_landscape.svg',
            top: 0.6583,
            right: 0.1288,
            bottom: 0.0455,
            left: 0.1288,
          ),
          AboutTarotLayer(
            '$_p/seeker_figure.svg',
            top: 0.3106,
            right: 0.3333,
            bottom: 0.1742,
            left: 0.2879,
            parallaxScale: 0.06,
          ),
          AboutTarotLayer(
            '$_p/seeker_lantern_glow.svg',
            top: 0.4242,
            right: 0.2121,
            bottom: 0.3409,
            left: 0.5682,
            parallaxScale: 0.10,
          ),
          AboutTarotLayer(
            '$_p/seeker_lantern.svg',
            top: 0.4602,
            right: 0.2955,
            bottom: 0.3864,
            left: 0.6136,
            parallaxScale: 0.08,
          ),
        ],
      ),
    ],
  ),
  AboutHierarchyTier(
    heading: 'LEVEL 2',
    subtitle: 'Four paths of service | The Vanguard',
    roles: [
      AboutTarotRoleSpec(
        id: 'adventurer',
        numeral: 'II',
        title: 'Adventurer',
        levelLabel: 'LEVEL 2 · THE VANGUARD',
        tierSubtitle: 'Four paths of service | The Vanguard',
        standingSummary: 'Vanguard Branch · 25–99 Truth Points',
        unlockRequirement:
            'Unlocked at 25 Truth Points; choose this permanent calling here in About Us.',
        loreDescription:
            'Where the archive’s maps end, Adventurers step forward. They cross fractured horizons and sealed ruins to retrieve relics before their provenance fades from memory.',
        duties: [
          'Transcribe newly discovered artifacts and field recovery logs (+5 TP per submission).',
          'Document historical origins, recovery circumstances, and early hazard signs.',
          'Submit discoveries through Transcribe for Council review and canonization.',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_standard.svg'),
          AboutTarotLayer(
            '$_p/adventurer_arched_frame.svg',
            top: 0.0379,
            right: 0.0379,
            bottom: 0.0758,
            left: 0.0379,
          ),
          AboutTarotLayer(
            '$_p/adventurer_rising_sun.svg',
            top: 0.1667,
            right: 0.2955,
            bottom: 0.5682,
            left: 0.2955,
            parallaxScale: 0.07,
          ),
          AboutTarotLayer(
            '$_p/adventurer_distant_mountains.svg',
            top: 0.3258,
            right: 0.1515,
            bottom: 0.2879,
            left: 0.1515,
            parallaxScale: 0.03,
          ),
          AboutTarotLayer(
            '$_p/adventurer_figure.svg',
            top: 0.3693,
            right: 0.2879,
            bottom: 0.1288,
            left: 0.3182,
            parallaxScale: 0.06,
          ),
          AboutTarotLayer(
            '$_p/adventurer_walking_staff.svg',
            top: 0.4621,
            right: 0.2727,
            bottom: 0.1439,
            left: 0.6894,
            parallaxScale: 0.06,
          ),
          AboutTarotLayer(
            '$_p/adventurer_foreground_etching.svg',
            top: 0.7576,
            right: 0.1742,
            bottom: 0.1288,
            left: 0.1818,
          ),
        ],
      ),
      AboutTarotRoleSpec(
        id: 'enforcer',
        numeral: 'III',
        title: 'Enforcer',
        levelLabel: 'LEVEL 2 · THE VANGUARD',
        tierSubtitle: 'Four paths of service | The Vanguard',
        standingSummary: 'Vanguard Branch · 25–99 Truth Points',
        unlockRequirement:
            'Unlocked at 25 Truth Points; choose this permanent calling here in About Us.',
        loreDescription:
            'Not every relic wishes to remain catalogued. Enforcers stand as shield and blade between unstable anomalies and the keepers who record them.',
        duties: [
          'Catalogue cursed or dangerous anomalies with clear warning protocols.',
          'Flag hazardous or misleading logs through community rating stewardship.',
          'Draft defensive field entries across Realms, Entities, and Relics.',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_standard.svg'),
          AboutTarotLayer(
            '$_p/enforcer_arched_frame.svg',
            top: 0.0758,
            right: 0.1136,
            bottom: 0.1136,
            left: 0.1136,
          ),
          AboutTarotLayer(
            '$_p/enforcer_radiant_halo.svg',
            top: 0.1288,
            right: 0.2273,
            bottom: 0.4091,
            left: 0.2273,
            parallaxScale: 0.07,
          ),
          AboutTarotLayer(
            '$_p/enforcer_shield.svg',
            top: 0.3333,
            right: 0.2955,
            bottom: 0.1970,
            left: 0.2955,
            parallaxScale: 0.05,
          ),
          AboutTarotLayer(
            '$_p/enforcer_sword.svg',
            top: 0.1894,
            right: 0.3712,
            bottom: 0.1439,
            left: 0.3712,
            parallaxScale: 0.08,
          ),
          AboutTarotLayer(
            '$_p/enforcer_stars.svg',
            top: 0.5530,
            right: 0.1591,
            bottom: 0.2803,
            left: 0.1591,
            parallaxScale: 0.04,
          ),
        ],
      ),
      AboutTarotRoleSpec(
        id: 'architect',
        numeral: 'IV',
        title: 'Architect',
        levelLabel: 'LEVEL 2 · THE VANGUARD',
        tierSubtitle: 'Four paths of service | The Vanguard',
        standingSummary: 'Vanguard Branch · 25–99 Truth Points',
        unlockRequirement:
            'Unlocked at 25 Truth Points; choose this permanent calling here in About Us.',
        loreDescription:
            'Architects measure what others only fear. With compass and sacred geometry, they design the vaults, wards, and archival structures that keep chaotic phenomena contained.',
        duties: [
          'Author structured dossiers detailing containment geometry and planar coordinates.',
          'Link related realms, factions, and artifacts using Codex cross-references.',
          'Preserve technical specifications so future keepers can maintain each seal.',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_standard.svg'),
          AboutTarotLayer(
            '$_p/architect_arched_frame.svg',
            top: 0.0758,
            right: 0.0758,
            bottom: 0.0985,
            left: 0.0758,
          ),
          AboutTarotLayer(
            '$_p/architect_celestial_geometry.svg',
            top: 0.1212,
            right: 0.3636,
            bottom: 0.6061,
            left: 0.3636,
            parallaxScale: 0.08,
          ),
          AboutTarotLayer(
            '$_p/architect_temple.svg',
            top: 0.2803,
            right: 0.1818,
            bottom: 0.1364,
            left: 0.1818,
            parallaxScale: 0.03,
          ),
          AboutTarotLayer(
            '$_p/architect_compass_adjustment.svg',
            top: 0.5909,
            right: 0.3333,
            bottom: 0.3333,
            left: 0.3333,
            parallaxScale: 0.06,
          ),
          AboutTarotLayer(
            '$_p/architect_compass.svg',
            top: 0.2879,
            right: 0.3030,
            bottom: 0.2197,
            left: 0.3030,
            parallaxScale: 0.08,
          ),
          AboutTarotLayer(
            '$_p/architect_sparse_stars.svg',
            top: 0.2803,
            right: 0.1515,
            bottom: 0.0379,
            left: 0.1515,
          ),
        ],
      ),
      AboutTarotRoleSpec(
        id: 'observer',
        numeral: 'V',
        title: 'Observer',
        levelLabel: 'LEVEL 2 · THE VANGUARD',
        tierSubtitle: 'Four paths of service | The Vanguard',
        standingSummary: 'Vanguard Branch · 25–99 Truth Points',
        unlockRequirement:
            'Unlocked at 25 Truth Points; choose this permanent calling here in About Us.',
        loreDescription:
            'Nothing enters the Codex unobserved. Guided by astrolabe and watchful eye, Observers trace patterns across centuries, watching silent movements before they erupt into crises.',
        duties: [
          'Record witness testimonies, sightings, and shifting faction alignments.',
          'Maintain accurate dossier metadata and cross-division citations.',
          'Continue reading and reviewing catalogue records toward 100 Truth Points.',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_standard.svg'),
          AboutTarotLayer(
            '$_p/observer_arched_frame.svg',
            top: 0.0455,
            right: 0.1136,
            bottom: 0.0758,
            left: 0.1136,
          ),
          AboutTarotLayer(
            '$_p/observer_astrolabe.svg',
            top: 0.1629,
            right: 0.2424,
            bottom: 0.3182,
            left: 0.2424,
            parallaxScale: 0.05,
          ),
          AboutTarotLayer(
            '$_p/observer_watchful_eye.svg',
            top: 0.2879,
            right: 0.2955,
            bottom: 0.4394,
            left: 0.2955,
            parallaxScale: 0.09,
          ),
          AboutTarotLayer(
            '$_p/observer_crescent_moon.svg',
            top: 0.6894,
            right: 0.3333,
            bottom: 0.1515,
            left: 0.3333,
            parallaxScale: 0.06,
          ),
          AboutTarotLayer(
            '$_p/observer_celestial_details.svg',
            top: 0.5833,
            right: 0.1818,
            bottom: 0.1061,
            left: 0.1818,
          ),
        ],
      ),
    ],
  ),
  AboutHierarchyTier(
    heading: 'LEVEL 3',
    subtitle: 'Insight and understanding | The Scholar',
    roles: [
      AboutTarotRoleSpec(
        id: 'seer',
        numeral: 'VI',
        title: 'Seer',
        levelLabel: 'LEVEL 3 · THE SCHOLAR',
        tierSubtitle: 'Insight and understanding | The Scholar',
        standingSummary: 'Scholar Branch · 100+ Truth Points or Author',
        unlockRequirement:
            'Unlocked naturally at 100 Truth Points (or Author standing); choose this permanent calling here in About Us.',
        loreDescription:
            'Through clairvoyance and memory resonance, Seers look past tarnished surfaces into the living moment an artifact was forged—capturing voices and visions no ink alone could invent.',
        duties: [
          'Compose richly formatted Clairvoyance memory logs and custom ambient backdrops.',
          'Stage revisions and addendum memorandums on published catalogue entries.',
          'Guide fellow keepers by illuminating hidden links between distant anomalies.',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_standard.svg'),
          AboutTarotLayer(
            '$_p/seer_arched_frame.svg',
            top: 0.0303,
            right: 0.0909,
            bottom: 0.0682,
            left: 0.0909,
          ),
          AboutTarotLayer(
            '$_p/seer_orb_radiance.svg',
            top: 0.1515,
            right: 0.2727,
            bottom: 0.4091,
            left: 0.2727,
            parallaxScale: 0.09,
          ),
          AboutTarotLayer(
            '$_p/seer_crystal_orb.svg',
            top: 0.1932,
            right: 0.3144,
            bottom: 0.4356,
            left: 0.3144,
            parallaxScale: 0.08,
          ),
          AboutTarotLayer(
            '$_p/seer_left_hand.svg',
            top: 0.2989,
            right: 0.5379,
            bottom: 0.0758,
            left: 0.1515,
            parallaxScale: 0.04,
          ),
          AboutTarotLayer(
            '$_p/seer_right_hand.svg',
            top: 0.2989,
            right: 0.1515,
            bottom: 0.0758,
            left: 0.5379,
            parallaxScale: 0.04,
          ),
          AboutTarotLayer(
            '$_p/seer_lower_ornament.svg',
            top: 0.6061,
            right: 0.4318,
            bottom: 0.0977,
            left: 0.4318,
          ),
        ],
      ),
      AboutTarotRoleSpec(
        id: 'sage',
        numeral: 'VII',
        title: 'Sage',
        levelLabel: 'LEVEL 3 · THE SCHOLAR',
        tierSubtitle: 'Insight and understanding | The Scholar',
        standingSummary: 'Scholar Branch · 100+ Truth Points or Author',
        unlockRequirement:
            'Unlocked naturally at 100 Truth Points (or Author standing); choose this permanent calling here in About Us.',
        loreDescription:
            'Sages tend the living tree of knowledge rooted in the ancient tome. They weave scattered accounts into coherent history so wisdom endures across every turning of the archive.',
        duties: [
          'Synthesize deep lore across Realms, Factions, Entities, and Artifact records.',
          'Refine existing canons through carefully researched revisions and memorandums.',
          'Represents the pinnacle of natural Truth Point progression (Level 3 cap).',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_standard.svg'),
          AboutTarotLayer(
            '$_p/sage_arched_frame.svg',
            top: 0.0303,
            right: 0.0455,
            bottom: 0.0379,
            left: 0.0455,
          ),
          AboutTarotLayer(
            '$_p/sage_halo_sun.svg',
            top: 0.1212,
            right: 0.3788,
            bottom: 0.6515,
            left: 0.3788,
            parallaxScale: 0.09,
          ),
          AboutTarotLayer(
            '$_p/sage_radiance.svg',
            top: 0.3106,
            right: 0.1818,
            bottom: 0.3561,
            left: 0.1818,
            parallaxScale: 0.06,
          ),
          AboutTarotLayer(
            '$_p/sage_ancient_book.svg',
            top: 0.6433,
            right: 0.1667,
            bottom: 0.1288,
            left: 0.1667,
            parallaxScale: 0.04,
          ),
          AboutTarotLayer(
            '$_p/sage_knowledge_tree.svg',
            top: 0.3106,
            right: 0.2489,
            bottom: 0.2576,
            left: 0.2489,
            parallaxScale: 0.07,
          ),
        ],
      ),
    ],
  ),
  AboutHierarchyTier(
    heading: 'LEVEL 4',
    subtitle: 'The pursuit of truth',
    roles: [
      AboutTarotRoleSpec(
        id: 'inquisitor',
        numeral: 'VIII',
        title: 'Inquisitor',
        levelLabel: 'LEVEL 4 · THE COUNCIL',
        tierSubtitle: 'The pursuit of truth',
        standingSummary: 'Council Standing · Moderator Authority',
        unlockRequirement:
            'Conferred by an Overseer in the Council Chamber (not earned by TP alone).',
        loreDescription:
            'Masked and sworn to impartial scales, Inquisitors weigh every newly submitted record against canon truth—separating authentic discovery from fabrication or corruption.',
        duties: [
          'Review pending artifact and lore submissions in the Council Chamber.',
          'Approve canon numbers, adjudicate published revisions, and retract flagged entries.',
          'Uphold archival integrity and fair standards across every division.',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_standard.svg'),
          AboutTarotLayer(
            '$_p/inquisitor_arched_frame.svg',
            top: 0.0758,
            right: 0.0985,
            bottom: 0.0985,
            left: 0.0985,
          ),
          AboutTarotLayer(
            '$_p/inquisitor_radiant_star.svg',
            top: 0.1288,
            right: 0.3939,
            bottom: 0.7045,
            left: 0.3939,
            parallaxScale: 0.09,
          ),
          AboutTarotLayer(
            '$_p/inquisitor_judge_robes.svg',
            top: 0.5000,
            right: 0.2348,
            bottom: 0.1364,
            left: 0.2348,
          ),
          AboutTarotLayer(
            '$_p/inquisitor_hood_and_mask.svg',
            top: 0.3030,
            right: 0.3712,
            bottom: 0.4242,
            left: 0.3712,
            parallaxScale: 0.05,
          ),
          AboutTarotLayer(
            '$_p/inquisitor_balanced_scales.svg',
            top: 0.5076,
            right: 0.1667,
            bottom: 0.2727,
            left: 0.1667,
            parallaxScale: 0.08,
          ),
          AboutTarotLayer(
            '$_p/inquisitor_judges_hands.svg',
            top: 0.5606,
            right: 0.3258,
            bottom: 0.3182,
            left: 0.3258,
            parallaxScale: 0.05,
          ),
          AboutTarotLayer(
            '$_p/inquisitor_lower_ornament.svg',
            top: 0.7652,
            right: 0.1742,
            bottom: 0.1364,
            left: 0.1742,
          ),
        ],
      ),
    ],
  ),
  AboutHierarchyTier(
    heading: 'LEVEL 5',
    subtitle: 'Guardianship of the whole',
    roles: [
      AboutTarotRoleSpec(
        id: 'overseer',
        numeral: 'IX',
        title: 'Overseer',
        levelLabel: 'LEVEL 5 · HIGH CUSTODIAN',
        tierSubtitle: 'Guardianship of the whole',
        standingSummary: 'Council Standing · Admin Authority',
        unlockRequirement:
            'Highest visible Council rank; granted by sovereign Overseer authority.',
        loreDescription:
            'Flanked by twin pillars and crowned beneath the Great Eye, Overseers watch over the entire Codex Catalogue—stewarding its laws, featured chronicles, and the balance of the Council.',
        duties: [
          'Govern catalogue settings, classifications, eras, and featured chapter curation.',
          'Confer Council promotions and safeguard long-term relic asset infrastructure.',
          'Hold final visible authority over archival canon and preservation.',
        ],
        layers: [
          AboutTarotLayer('$_p/frame_overseer.svg'),
          AboutTarotLayer(
            '$_p/overseer_celestial_halo.svg',
            top: 0.2500,
            right: 0.1818,
            bottom: 0.1136,
            left: 0.1818,
            parallaxScale: 0.07,
          ),
          AboutTarotLayer(
            '$_p/overseer_left_guardian.svg',
            top: 0.2727,
            right: 0.7803,
            bottom: 0.1515,
            left: 0.0985,
          ),
          AboutTarotLayer(
            '$_p/overseer_right_guardian.svg',
            top: 0.2727,
            right: 0.0985,
            bottom: 0.1515,
            left: 0.7803,
          ),
          AboutTarotLayer(
            '$_p/overseer_floating_crown.svg',
            top: 0.0833,
            right: 0.3371,
            bottom: 0.6326,
            left: 0.3371,
            parallaxScale: 0.09,
          ),
          AboutTarotLayer(
            '$_p/overseer_great_eye.svg',
            top: 0.3902,
            right: 0.2500,
            bottom: 0.3182,
            left: 0.2500,
            parallaxScale: 0.08,
          ),
          AboutTarotLayer(
            '$_p/overseer_lower_ornament.svg',
            top: 0.7121,
            right: 0.3636,
            bottom: 0.0886,
            left: 0.3636,
          ),
        ],
      ),
    ],
  ),
  AboutHierarchyTier(
    heading: 'BEYOND THE KNOWN',
    centeredHeading: true,
    footerCaption: 'A name unwritten. A purpose unrevealed.',
    roles: [
      AboutTarotRoleSpec(
        id: 'mystery',
        numeral: 'X',
        title: '???',
        levelLabel: 'BEYOND THE KNOWN · UNRECORDED',
        tierSubtitle: 'A name unwritten. A purpose unrevealed.',
        standingSummary: 'Unlisted Standing · Sealed from Ledger',
        unlockRequirement:
            'No threshold, vote, or petition opens the Tenth Door.',
        loreDescription:
            'Behind closed celestial doors stands a silhouette absent from every public roster. Keepers whisper that when the archive’s oldest laws shift in silence, it is this unseen hand that turns the page.',
        duties: [
          'Absent from all public hierarchy registries and promotion ledgers.',
          'Presence inferred only where sealed doors open without a visible key.',
          'The archive remembers—even what it is forbidden to name.',
        ],
        isMystery: true,
        layers: [
          AboutTarotLayer('$_p/frame_mystery.svg'),
          AboutTarotLayer(
            '$_p/mystery_archway.svg',
            top: 0.0909,
            right: 0.1591,
            bottom: 0.0909,
            left: 0.1591,
          ),
          AboutTarotLayer(
            '$_p/mystery_eclipsed_halo.svg',
            top: 0.1667,
            right: 0.3333,
            bottom: 0.5455,
            left: 0.3333,
            parallaxScale: 0.08,
          ),
          AboutTarotLayer(
            '$_p/mystery_shrouded_figure.svg',
            top: 0.2576,
            right: 0.2955,
            bottom: 0.1591,
            left: 0.2955,
            parallaxScale: 0.05,
          ),
          AboutTarotLayer(
            '$_p/mystery_closed_celestial_doors.svg',
            top: 0.1591,
            right: 0.2576,
            bottom: 0.1591,
            left: 0.2576,
            parallaxScale: 0.03,
          ),
          AboutTarotLayer(
            '$_p/mystery_outer_ornaments.svg',
            top: 0.3803,
            right: 0.1061,
            bottom: 0.1818,
            left: 0.1061,
          ),
        ],
      ),
    ],
  ),
];
