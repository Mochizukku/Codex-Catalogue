import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:codex_catalouge/core/markup/codex_markup.dart';
import 'package:codex_catalouge/core/markup/codex_markup_controller.dart';
import 'package:codex_catalouge/core/media/codex_image_processor.dart';
import 'package:codex_catalouge/core/startup/codex_preloader.dart';
import 'package:codex_catalouge/core/theme/codex_theme.dart';
import 'package:codex_catalouge/core/theme/codex_tokens.dart';
import 'package:codex_catalouge/models/lore_config.dart';
import 'package:codex_catalouge/features/about/about_role_data.dart';
import 'package:codex_catalouge/features/about/about_role_detail_screen.dart';
import 'package:codex_catalouge/features/about/about_us_screen.dart';
import 'package:codex_catalouge/features/about/widgets/about_tarot_card.dart';
import 'package:codex_catalouge/features/archive/archive_hub_page.dart';
import 'package:codex_catalouge/features/archive/archive_screen.dart';
import 'package:codex_catalouge/features/archive/artifacts_archive_page.dart';
import 'package:codex_catalouge/features/archive/lore_division_page.dart';
import 'package:codex_catalouge/features/council/council_screen.dart';
import 'package:codex_catalouge/features/archive/lore_entry_detail_screen.dart';
import 'package:codex_catalouge/features/auth/auth_screen.dart';
import 'package:codex_catalouge/features/auth/the_mark_ritual_overlay.dart';
import 'package:codex_catalouge/features/landing/arcane_backdrop.dart';
import 'package:codex_catalouge/features/landing/ethereal_mist_overlay.dart';
import 'package:codex_catalouge/features/landing/codex_landing_copy.dart';
import 'package:codex_catalouge/features/landing/landing_screen.dart';
import 'package:codex_catalouge/features/reader/reader_screen.dart';
import 'package:codex_catalouge/features/sanctum/sanctum_screen.dart';
import 'package:codex_catalouge/features/sanctum/sanctum_settings_screen.dart';
import 'package:codex_catalouge/features/transcribe/transcribe_screen.dart';
import 'package:codex_catalouge/features/transcribe/widgets/chapter_composer.dart';
import 'package:codex_catalouge/features/transcribe/widgets/fullscreen_editor_screen.dart';
import 'package:codex_catalouge/features/transcribe/widgets/relic_crop_dialog.dart';
import 'package:codex_catalouge/main.dart';
import 'package:codex_catalouge/models/app_user.dart';
import 'package:codex_catalouge/models/artifact.dart';
import 'package:codex_catalouge/models/codex_backdrop_style.dart';
import 'package:codex_catalouge/models/hierarchy_roster_entry.dart';
import 'package:codex_catalouge/models/lore_entry.dart';
import 'package:codex_catalouge/widgets/codex_rich_text.dart';
import 'package:codex_catalouge/providers/codex_providers.dart';
import 'package:codex_catalouge/services/app_update_service.dart';
import 'package:codex_catalouge/services/auth_service.dart';
import 'package:codex_catalouge/services/firestore_service.dart';
import 'package:codex_catalouge/widgets/codex_ambient_shell.dart';
import 'package:codex_catalouge/widgets/codex_components.dart';
import 'package:codex_catalouge/widgets/codex_page_transition.dart';
import 'package:codex_catalouge/widgets/codex_reading_portal.dart';
import 'package:codex_catalouge/widgets/codex_update_prompt.dart';
import 'package:codex_catalouge/widgets/floating_runes_overlay.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuthService implements AuthService {
  _FakeAuthService({this.onSignUp});

  final Future<AppUser> Function({
    required String email,
    required String password,
    required String displayName,
  })?
  onSignUp;

  int signUpCalls = 0;
  int signInCalls = 0;
  int signOutCalls = 0;

  @override
  User? get currentFirebaseUser => null;

  @override
  Stream<User?> get authStateChanges => Stream.value(null);

  @override
  Stream<AppUser?> watchCurrentUser() => Stream.value(null);

  @override
  void notifyUserTruthPointsUpdated(String userId, int newTruthPoints) {}

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
    required String displayName,
  }) {
    signUpCalls++;
    if (onSignUp != null) {
      return onSignUp!(
        email: email,
        password: password,
        displayName: displayName,
      );
    }
    return Future.value(
      AppUser(
        uid: 'u_new',
        displayName: displayName,
        email: email,
        createdAt: DateTime(2026),
      ),
    );
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    signInCalls++;
  }

  @override
  Future<void> updateDisplayName(String displayName) async {}

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

Artifact _sampleArtifact({
  String id = 'art_0417',
  int number = 417,
  String title = 'The Ledger That Remembers Debts',
  AnomalyClass anomalyClass = AnomalyClass.cursed,
  String origin = 'Rome',
  int upvotes = 128,
  int downvotes = 0,
}) => Artifact(
  id: id,
  artifactNumber: number,
  title: title,
  anomalyClass: anomalyClass,
  historicalOrigin: origin,
  discovererPerspective: 'Roman Clerk',
  adventurerRecoveryNote: 'REDACTED',
  clairvoyanceName: 'Author #1',
  chapterContent:
      'I found it beneath the third step of the treasury.\n\nEvery name I read aloud turned a shade paler.',
  authorId: 'author_1',
  status: ArtifactStatus.approved,
  isOfficialCanon: true,
  upvotes: upvotes,
  downvotes: downvotes,
  updatedAt: DateTime(2026),
);

void main() {
  testWidgets('Guest landing page leads to Archive and Truth Gate warning', (
    tester,
  ) async {
    final sample = _sampleArtifact();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseReadyProvider.overrideWith((ref) => false),
          currentUserProvider.overrideWith((ref) => Stream.value(null)),
          approvedArtifactsProvider.overrideWith(
            (ref) => Stream.value([sample]),
          ),
        ],
        child: const CodexCatalogueApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CODEX CATALOGUE'), findsOneWidget);
    expect(find.textContaining('Puppeteer'), findsNothing);
    expect(find.text('Join the Organization'), findsOneWidget);
    expect(find.text(kCodexBriefDescription), findsOneWidget);
    expect(find.textContaining('Lorem ipsum'), findsNothing);
    expect(find.text('FEATURED CHAPTERS'), findsNothing);

    final browseLink = find.text('Browse the Grand Archive');
    await tester.ensureVisible(browseLink);
    await tester.pumpAndSettle();
    await tester.tap(browseLink);
    await tester.pumpAndSettle();

    expect(find.text('Artifacts'), findsOneWidget);
    expect(find.text('Realm'), findsOneWidget);
    expect(find.text('Group of Interest'), findsOneWidget);
    expect(find.text('Entities'), findsOneWidget);

    await tester.tap(find.text('Artifacts'));
    await tester.pumpAndSettle();

    expect(find.text('Artifact [0417]'), findsOneWidget);
    await tester.tap(find.text('The Ledger That Remembers Debts'));
    await tester.pumpAndSettle();

    expect(find.text('THOU SHALL NOT SEE BEYOND'), findsOneWidget);
  });

  testWidgets('Reader shows redacted fallback, theme toolbar, and flagged gate', (
    tester,
  ) async {
    final flagged = _sampleArtifact(
      id: 'art_0508',
      number: 508,
      title: 'The Hollow Oar of Piraeus',
      anomalyClass: AnomalyClass.dangerous,
      origin: 'Athens',
      upvotes: 0,
      downvotes: 12,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseReadyProvider.overrideWith((ref) => false),
          currentUserProvider.overrideWith(
            (ref) => Stream.value(
              AppUser(
                uid: 'u1',
                displayName: 'Seer',
                email: 'seer@codex.org',
                createdAt: DateTime(2026),
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: ReaderScreen(artifact: flagged),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Flagged anomaly'), findsOneWidget);
    await tester.tap(find.text('Proceed anyway'));
    await tester.pumpAndSettle();

    expect(
      find.text('[VISION FRAGMENT CORRUPTED]\nVISUAL DATA REDACTED'),
      findsOneWidget,
    );

    await tester.tap(find.text('Papyrus'));
    await tester.pumpAndSettle();
    expect(find.text('Artifact [0508]'), findsOneWidget);
  });

  testWidgets('Sanctum gates Council button to Admin/Moderator roles', (
    tester,
  ) async {
    final reader = AppUser(
      uid: 'r1',
      displayName: 'Seeker_1',
      email: 'r1@codex.org',
      role: UserRole.reader,
      createdAt: DateTime(2026),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseReadyProvider.overrideWith((ref) => false),
          currentUserProvider.overrideWith((ref) => Stream.value(reader)),
        ],
        child: MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: const Scaffold(body: SanctumScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Open Council Chamber'), findsNothing);
  });

  testWidgets(
    'Landing CTA morphs to Join the Cult on hover and tap-loading, and slider paginates',
    (tester) async {
      var signUpCalls = 0;
      const featuredFromAdmin = <FeaturedChapterEntry>[
        FeaturedChapterEntry(
          division: ArchiveDivision.artifacts,
          entryId: 'art_feat_1',
          chapterLabel: 'ARTIFACT [0001]',
          title: 'Chronicle of the Pale Astrolabe',
          originTag: 'Ancient Egypt',
          synopsis: 'Recovered bronze dial with shifting constellations.',
          accentHex: '#A679CF',
        ),
        FeaturedChapterEntry(
          division: ArchiveDivision.entities,
          entryId: 'ent_feat_1',
          chapterLabel: 'ENTITIES · ENT-0001',
          title: 'The Hollow Cartographer',
          originTag: 'Outer Veil',
          synopsis: 'Inscribes corridors before surveyors enter them.',
          accentHex: '#D0604A',
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            loreConfigProvider.overrideWith(
              (ref) => Stream.value(
                const LoreConfig(featuredChapters: featuredFromAdmin),
              ),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: LandingScreen(
              onEnterArchive: () {},
              onSignUp: () => signUpCalls++,
              onSignIn: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      final ctaFinder = find.text('Join the Organization');
      expect(ctaFinder, findsOneWidget);
      expect(find.text('UNCOVER THE ARCHIVE'), findsOneWidget);

      final titleFinder = find.text('CODEX CATALOGUE');
      final titleRectIdle = tester.getRect(titleFinder);

      // Trigger lava-lamp title animation (~1.8s) and confirm title position never shifts.
      await tester.pump(const Duration(milliseconds: 1850));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.getRect(titleFinder), titleRectIdle);

      // Description starts hidden below the centered hero viewport.
      final descOpacityFinder = find.ancestor(
        of: find.text(kCodexBriefDescription),
        matching: find.byType(AnimatedOpacity),
      );
      expect(tester.widget<AnimatedOpacity>(descOpacityFinder).opacity, 0.0);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();

      // Rapid hover enter/exit/enter does not throw duplicate key assertions.
      await mouse.moveTo(tester.getCenter(ctaFinder));
      await tester.pump(const Duration(milliseconds: 50));
      await mouse.moveTo(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 50));
      await mouse.moveTo(tester.getCenter(find.text('Join the Organization')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Join the Cult'), findsOneWidget);

      // Exit hover restores "Join the Organization".
      await mouse.moveTo(const Offset(5, 5));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Join the Organization'), findsOneWidget);
      await mouse.removePointer();

      // Tap (mobile flow) shows "Join the Cult" loading state, then triggers onSignUp.
      await tester.tap(find.text('Join the Organization'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Join the Cult'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(signUpCalls, 0);

      await tester.pump(const Duration(milliseconds: 450));
      expect(signUpCalls, 1);

      // Tapping scroll cue scrolls down and reveals description with floating letters.
      await tester.tap(find.text('UNCOVER THE ARCHIVE'));
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(descOpacityFinder).opacity, 1.0);
      expect(find.text(kCodexBriefDescription), findsOneWidget);

      // Slider arrow advances to the second Admin-featured chapter.
      final nextArrow = find.byIcon(Icons.chevron_right);
      await tester.ensureVisible(nextArrow);
      await tester.pumpAndSettle();
      await tester.tap(nextArrow);
      await tester.pumpAndSettle();
      expect(find.text('The Hollow Cartographer'), findsOneWidget);

      // Scrolling back to top resets the reveal state so it can replay.
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, 900),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(descOpacityFinder).opacity, 0.0);
    },
  );

  testWidgets(
    'FloatingRunesOverlay spawns random runes, responds to press/drag, and preserves child taps',
    (tester) async {
      var childTapped = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: Scaffold(
            body: FloatingRunesOverlay(
              initialDelay: const Duration(milliseconds: 50),
              burstInterval: const Duration(seconds: 10),
              burstDuration: const Duration(milliseconds: 600),
              hitRadius: 1000,
              child: Center(
                child: ElevatedButton(
                  onPressed: () => childTapped++,
                  child: const Text('Child Button'),
                ),
              ),
            ),
          ),
        ),
      );

      // Advance past initialDelay so a burst starts.
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 120));

      // Drag across the overlay to deflect active runes.
      await tester.dragFrom(const Offset(100, 200), const Offset(180, -60));
      await tester.pump(const Duration(milliseconds: 120));

      // Tapping child widget still works through translucent Listener.
      await tester.tap(find.text('Child Button'));
      await tester.pumpAndSettle();
      expect(childTapped, 1);
    },
  );

  testWidgets(
    'AuthScreen Sign Up plays crimson Mark ritual into Sign In, then Sign In awakens into Dashboard',
    (tester) async {
      final fakeAuth = _FakeAuthService();
      var enteredDashboard = 0;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            authServiceProvider.overrideWithValue(fakeAuth),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: AuthScreen(
              initialSignUp: true,
              onSuccess: () => enteredDashboard++,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(ArcaneBackdrop), findsOneWidget);
      expect(find.byType(FloatingRunesOverlay), findsOneWidget);
      expect(find.text('OBTAIN THE MARK'), findsOneWidget);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Seer_Test');
      await tester.enterText(fields.at(1), 'seer@codex.org');
      await tester.enterText(fields.at(2), 'secret123');
      await tester.enterText(fields.at(3), 'secret123');

      final signUpBtn = find.text('Sign Up & Behold ᛏᚱᚢᛏᚺ');
      await tester.ensureVisible(signUpBtn);
      await tester.tap(signUpBtn);
      await tester.pump();
      expect(fakeAuth.signUpCalls, 1);
      expect(fakeAuth.signOutCalls, 1);

      // Let the 3000ms crimson Mark ritual complete and transition to Sign In.
      await tester.pumpAndSettle();
      expect(find.text('SANCTUM AUTHENTICATION'), findsOneWidget);
      expect(enteredDashboard, 0);
      expect(find.text('seer@codex.org'), findsOneWidget);
      expect(find.text('secret123'), findsNothing);

      // Enter password and Sign In -> Sanctum Awakening -> Dashboard callback.
      await tester.enterText(find.byType(TextField).at(1), 'secret123');
      final signInBtn = find.text('Sign In');
      await tester.ensureVisible(signInBtn);
      await tester.tap(signInBtn);
      await tester.pump();
      expect(fakeAuth.signInCalls, 1);

      await tester.pumpAndSettle();
      expect(enteredDashboard, 1);
    },
  );

  testWidgets(
    'Archive search/sort filters artifacts and Sanctum switches all 3 theme modes',
    (tester) async {
      final first = _sampleArtifact(
        id: 'a1',
        number: 101,
        title: 'Obelisk of Whispering Sand',
        origin: 'Ancient Egypt',
        upvotes: 12,
      );
      final second = _sampleArtifact(
        id: 'a2',
        number: 204,
        title: 'Brass Astrolabe of Athens',
        origin: 'Athens',
        upvotes: 90,
      );

      final container = ProviderContainer(
        overrides: [
          firebaseReadyProvider.overrideWith((ref) => false),
          currentUserProvider.overrideWith((ref) => Stream.value(null)),
          approvedArtifactsProvider.overrideWith(
            (ref) => Stream.value([first, second]),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: ArchiveScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Artifacts'));
      await tester.pumpAndSettle();

      expect(find.text('Obelisk of Whispering Sand'), findsOneWidget);
      expect(find.text('Brass Astrolabe of Athens'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Astrolabe');
      await tester.pumpAndSettle();
      expect(find.text('Brass Astrolabe of Athens'), findsOneWidget);
      expect(find.text('Obelisk of Whispering Sand'), findsNothing);

      // Verify Sanctum Settings houses Archive Appearance and switches all 3 theme modes.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: SanctumScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Archive Appearance is inside Settings, not directly on Profile
      expect(find.text('Archive Appearance'), findsNothing);
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      expect(find.byType(SanctumSettingsScreen), findsOneWidget);
      expect(find.text('Archive Appearance'), findsOneWidget);

      await tester.tap(find.text('Papyrus'));
      await tester.pumpAndSettle();
      expect(container.read(globalThemeModeProvider), CodexThemeMode.papyrus);

      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      expect(container.read(globalThemeModeProvider), CodexThemeMode.light);
    },
  );

  testWidgets('AuthScreen Sign Up validates inputs, confirm password, and firebaseReady', (
    tester,
  ) async {
    var firebaseReady = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseReadyProvider.overrideWith((ref) => firebaseReady),
          authServiceProvider.overrideWithValue(_FakeAuthService()),
        ],
        child: MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: const AuthScreen(initialSignUp: true),
        ),
      ),
    );
    await tester.pump();

    final submitBtn = find.text('Sign Up & Behold ᛏᚱᚢᛏᚺ');

    // Empty name
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Enter your Seeker title.'), findsOneWidget);

    // Invalid email
    await tester.enterText(find.byType(TextField).at(0), 'Seer_One');
    await tester.enterText(find.byType(TextField).at(1), 'bad-email');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    // Weak password (short / missing letters or numbers)
    await tester.enterText(find.byType(TextField).at(1), 'seer@codex.org');
    await tester.enterText(find.byType(TextField).at(2), '123');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(
      find.text(
        'Password must be at least 8 characters and include a letter and a number.',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).at(2), 'onlyletters');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(
      find.text(
        'Password must be at least 8 characters and include a letter and a number.',
      ),
      findsOneWidget,
    );

    // Mismatched confirm password
    await tester.enterText(find.byType(TextField).at(2), 'secret12');
    await tester.enterText(find.byType(TextField).at(3), 'different');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Passwords do not match.'), findsOneWidget);

    // Firebase not ready
    await tester.enterText(find.byType(TextField).at(3), 'secret12');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(
      find.text(
        'Firebase is not configured yet. Follow SETUP.md to link your project.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('AuthScreen Sign Up succeeds and formats FirebaseAuthException', (
    tester,
  ) async {
    String? capturedEmail;
    String? capturedName;
    var succeeded = false;
    var shouldThrowDuplicate = false;

    final fakeAuth = _FakeAuthService(
      onSignUp: ({
        required email,
        required password,
        required displayName,
      }) async {
        if (shouldThrowDuplicate) {
          throw FirebaseAuthException(code: 'email-already-in-use');
        }
        capturedEmail = email;
        capturedName = displayName;
        return AppUser(
          uid: 'u1',
          displayName: displayName,
          email: email,
          createdAt: DateTime(2026),
        );
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseReadyProvider.overrideWith((ref) => true),
          authServiceProvider.overrideWithValue(fakeAuth),
        ],
        child: MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: AuthScreen(
            initialSignUp: true,
            onSuccess: () => succeeded = true,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.enterText(find.byType(TextField).at(0), '  Seer_Manayon  ');
    await tester.enterText(find.byType(TextField).at(1), '  seer@codex.org  ');
    await tester.enterText(find.byType(TextField).at(2), 'secret12');
    await tester.enterText(find.byType(TextField).at(3), 'secret12');

    // Toggle password visibility
    final showPassBtn = find.byTooltip('Show password').first;
    await tester.ensureVisible(showPassBtn);
    await tester.pump();
    await tester.tap(showPassBtn);
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(2)).obscureText,
      isFalse,
    );

    // Duplicate email error formatting
    shouldThrowDuplicate = true;
    final submitBtn = find.text('Sign Up & Behold ᛏᚱᚢᛏᚺ');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(
      find.text(
        'An account with this email already exists. Try signing in instead.',
      ),
      findsOneWidget,
    );
    expect(succeeded, isFalse);

    // Successful registration transitions to Sign In via crimson Mark ritual
    shouldThrowDuplicate = false;
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(capturedName, 'Seer_Manayon');
    expect(capturedEmail, 'seer@codex.org');
    expect(find.text('The Mark of Codex granted'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('SANCTUM AUTHENTICATION'), findsOneWidget);
    expect(succeeded, isFalse);
  });

  testWidgets(
    'showSanctumAwakeningTransition animates across phases and triggers callback at bloom peak',
    (tester) async {
      var entered = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showSanctumAwakeningTransition(
                  context,
                  onEnterDashboard: () => entered++,
                ),
                child: const Text('Awaken'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Awaken'));
      await tester.pump();

      // Core spark, astrolabe unfolding, and constellation phases (pre-peak)
      await tester.pump(const Duration(milliseconds: 250));
      expect(entered, 0);
      await tester.pump(const Duration(milliseconds: 900));
      expect(entered, 0);
      await tester.pump(const Duration(milliseconds: 800));
      expect(entered, 0);

      // Crosses peakThreshold (0.85 * 2600ms = 2210ms)
      await tester.pump(const Duration(milliseconds: 350));
      expect(entered, 1);

      // Finishes dissolve and removes overlay cleanly
      await tester.pumpAndSettle();
      expect(entered, 1);
    },
  );

  testWidgets(
    'RitualAnimationCache warmUp/clear and showTheMarkRitualTransition render across pre-baked phases',
    (tester) async {
      CodexPreloader.clearAnimationCaches();
      RitualAnimationCache.warmUp();
      var switched = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showTheMarkRitualTransition(
                  context,
                  onSwitchToSignIn: () => switched++,
                ),
                child: const Text('Grant Mark'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Grant Mark'));
      await tester.pump();

      // Pre-bloom stroke drawing & rune layer
      await tester.pump(const Duration(milliseconds: 500));
      expect(switched, 0);
      await tester.pump(const Duration(milliseconds: 1200));
      expect(switched, 0);

      // Pre-baked completedSealImage bloom phase (t >= 0.70 * 3000 = 2100ms)
      await tester.pump(const Duration(milliseconds: 500));
      expect(switched, 0);

      // Crosses peakThreshold (0.86 * 3000 = 2580ms)
      await tester.pump(const Duration(milliseconds: 500));
      expect(switched, 1);

      await tester.pumpAndSettle();
      expect(switched, 1);

      CodexPreloader.clearAnimationCaches();
    },
  );

  testWidgets(
    'Signing out from Sanctum calls signOut and returns to the Log In page',
    (tester) async {
      final userController = StreamController<AppUser?>.broadcast();
      addTearDown(userController.close);

      final fakeAuth = _FakeAuthService();
      final reader = AppUser(
        uid: 'u_out',
        displayName: 'Seer_Logout',
        email: 'logout@codex.org',
        role: UserRole.reader,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            authServiceProvider.overrideWithValue(fakeAuth),
            currentUserProvider.overrideWith((ref) => userController.stream),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
          ],
          child: const CodexCatalogueApp(),
        ),
      );

      // Finish startup preloader & let CodexRootGate subscribe to currentUserProvider.
      await tester.pumpAndSettle();
      userController.add(reader);
      await tester.pumpAndSettle();

      // Navigate to Sanctum tab
      await tester.tap(find.text('Sanctum'));
      await tester.pumpAndSettle();
      expect(find.text('Seer_Logout'), findsWidgets);

      final signOutBtn = find.text('Sign Out');
      await tester.ensureVisible(signOutBtn);
      await tester.tap(signOutBtn);
      await tester.pump();
      userController.add(null);
      await tester.pumpAndSettle();

      expect(fakeAuth.signOutCalls, 1);
      expect(find.text('Signed out'), findsOneWidget);
      expect(find.text('SANCTUM AUTHENTICATION'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
    },
  );

  LoreEntry testLore({
    required String id,
    required ArchiveDivision division,
    required int number,
    required String title,
    String classification = 'Cursed',
    String origin = 'Outer Veil',
    Map<String, String> attributes = const {},
  }) => LoreEntry(
    id: id,
    division: division,
    entryNumber: number,
    entryCode: division.formatNumberCode(number),
    title: title,
    classification: classification,
    originOrDomain: origin,
    summary: '$title summary.',
    dossierContent: '$title full dossier.',
    authorId: 'u_arch',
    status: ArtifactStatus.approved,
    attributes: attributes,
    updatedAt: DateTime(2026),
  );

  testWidgets(
    'Archive hub defaults Realm, Group of Interest, and Entities to 0 entries without hardcoded seeds',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_empty_hub',
                  displayName: 'Seeker_Empty',
                  email: 'empty@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('0 Realms'), findsOneWidget);
      expect(find.text('0 Factions'), findsOneWidget);
      expect(find.text('0 Entities'), findsOneWidget);

      await tester.tap(find.text('Realm'));
      await tester.pumpAndSettle();
      expect(find.text('No realms have been archived yet.'), findsOneWidget);
    },
  );

  testWidgets(
    'Archive hub navigates into Realm, Group of Interest, and Entities while preserving dashboard nav',
    (tester) async {
      final realmEntry = testLore(
        id: 'realm_1',
        division: ArchiveDivision.realms,
        number: 1,
        title: 'The Ashen Meridian',
      );
      final goiEntry = testLore(
        id: 'goi_1',
        division: ArchiveDivision.groupsOfInterest,
        number: 1,
        title: 'The Order of the Unblinking Thread',
      );
      final entityEntry = testLore(
        id: 'seed_ent_001',
        division: ArchiveDivision.entities,
        number: 1,
        title: 'The Lantern-Bearer of Kemet',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_arch',
                  displayName: 'Seeker_Archive',
                  email: 'arch@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            loreDivisionEntriesProvider(ArchiveDivision.realms)
                .overrideWith((ref) => Stream.value([realmEntry])),
            loreDivisionEntriesProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value([goiEntry])),
            loreDivisionEntriesProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value([entityEntry])),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Hub displays all 4 divisions with seed counts & dashboard nav remains visible
      expect(find.text('GRAND ARCHIVE'), findsOneWidget);
      expect(find.text('Artifacts'), findsOneWidget);
      expect(find.text('Realm'), findsOneWidget);
      expect(find.text('Group of Interest'), findsOneWidget);
      expect(find.text('Entities'), findsOneWidget);
      expect(find.text('Sanctum'), findsOneWidget);

      // Navigate to Realm
      await tester.tap(find.text('Realm'));
      await tester.pumpAndSettle();
      expect(find.text('The Ashen Meridian'), findsOneWidget);
      expect(find.text('Sanctum'), findsOneWidget);

      // Back to Hub
      await tester.tap(find.text('‹ Archive'));
      await tester.pumpAndSettle();
      expect(find.text('GRAND ARCHIVE'), findsOneWidget);

      // Navigate to Group of Interest
      final goiFinder = find.text('Group of Interest');
      await tester.ensureVisible(goiFinder);
      await tester.pumpAndSettle();
      await tester.tap(goiFinder);
      await tester.pumpAndSettle();
      expect(find.text('The Order of the Unblinking Thread'), findsOneWidget);

      await tester.tap(find.text('‹ Archive'));
      await tester.pumpAndSettle();

      // Navigate to Entities
      final entitiesFinder = find.text('Entities');
      await tester.ensureVisible(entitiesFinder);
      await tester.pumpAndSettle();
      await tester.tap(entitiesFinder);
      await tester.pumpAndSettle();
      expect(find.text('The Lantern-Bearer of Kemet'), findsOneWidget);
    },
  );

  testWidgets(
    'LoreDivisionPage filters entries, enforces Truth Gate for guests, and opens LoreEntryDetailScreen for Seekers',
    (tester) async {
      final entities = [
        testLore(
          id: 'ent_1',
          division: ArchiveDivision.entities,
          number: 1,
          title: 'The Lantern-Bearer of Kemet',
          classification: 'Cursed',
        ),
        testLore(
          id: 'ent_2',
          division: ArchiveDivision.entities,
          number: 2,
          title: 'The Choir-Moth of Delphi',
          classification: 'Beneficial',
        ),
        testLore(
          id: 'ent_3',
          division: ArchiveDivision.entities,
          number: 3,
          title: 'The Ink-Drinker',
          classification: 'Cursed',
        ),
      ];
      // Guest Truth Gate check on Entities
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
            loreDivisionEntriesProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value(entities)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(
              body: LoreDivisionPage(division: ArchiveDivision.entities),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The Lantern-Bearer of Kemet'), findsOneWidget);
      expect(find.text('The Choir-Moth of Delphi'), findsOneWidget);

      // Filter by classification chip
      await tester.tap(find.widgetWithText(CodexChip, 'Beneficial'));
      await tester.pumpAndSettle();
      expect(find.text('The Choir-Moth of Delphi'), findsOneWidget);
      expect(find.text('The Lantern-Bearer of Kemet'), findsNothing);

      // Search filter
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Ink-Drinker');
      await tester.pumpAndSettle();
      expect(find.text('The Ink-Drinker'), findsOneWidget);
      expect(find.text('The Choir-Moth of Delphi'), findsNothing);

      // Guest tapping entry triggers Truth Gate
      await tester.tap(find.text('The Ink-Drinker'));
      await tester.pumpAndSettle();
      expect(find.text('THOU SHALL NOT SEE BEYOND'), findsOneWidget);
      await tester.tap(find.text('Back to archive'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'LoreDivisionPage opens LoreEntryDetailScreen for Seekers with division metadata and theme toolbar',
    (tester) async {
      final seeker = AppUser(
        uid: 'u_lore',
        displayName: 'Seer_Lore',
        email: 'lore@codex.org',
        createdAt: DateTime(2026),
      );
      final realmEntry = testLore(
        id: 'realm_detail_1',
        division: ArchiveDivision.realms,
        number: 1,
        title: 'The Ashen Meridian',
        attributes: const {'Planar Stability': 'Unstable · Tidal Drift'},
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(seeker)),
            loreDivisionEntriesProvider(ArchiveDivision.realms)
                .overrideWith((ref) => Stream.value([realmEntry])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(
              body: LoreDivisionPage(division: ArchiveDivision.realms),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('The Ashen Meridian'));
      await tester.pumpAndSettle();

      expect(find.byType(LoreEntryDetailScreen), findsOneWidget);
      expect(find.text('Planar Stability'), findsOneWidget);
      expect(find.text('Unstable · Tidal Drift'), findsOneWidget);
      expect(find.text('ARCHIVED DOSSIER'), findsOneWidget);

      await tester.tap(find.text('Papyrus'));
      await tester.pumpAndSettle();
      expect(find.text('The Ashen Meridian'), findsOneWidget);
    },
  );

  testWidgets(
    'StudioWizardScreen lays out all fields on one page with Description, effects, and cross-log hyperlink picker',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_scribe',
                  displayName: 'Scribe_One',
                  email: 'scribe@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([_sampleArtifact()]),
            ),
            loreDivisionEntriesProvider(ArchiveDivision.entities).overrideWith(
              (ref) => Stream.value([
                testLore(
                  id: 'seed_ent_001',
                  division: ArchiveDivision.entities,
                  number: 1,
                  title: 'The Lantern-Bearer of Kemet',
                ),
              ]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Single-page layout: no step indicator or Next button
      expect(find.text('Step 1 of 4'), findsNothing);
      expect(find.text('Next'), findsNothing);
      expect(find.text('NEW TRANSCRIPTION'), findsOneWidget);
      expect(find.text('1 · Description'), findsOneWidget);
      expect(find.text('2 · Relic illustration'), findsOneWidget);
      expect(find.text('3 · Adventurer recovery log'), findsOneWidget);
      expect(find.text('4 · Discoverer POV chapter'), findsOneWidget);
      expect(find.text('Submit for review'), findsOneWidget);

      // Apply Font & Link Log tags in ChapterComposer
      final chapterField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('first person') ?? false),
      );
      await tester.ensureVisible(chapterField);
      await tester.pumpAndSettle();
      await tester.enterText(chapterField, 'EXAMPLE 111');
      await tester.pumpAndSettle();

      final fieldWidget = tester.widget<TextField>(chapterField);
      fieldWidget.controller!.selection = const TextSelection(
        baseOffset: 0,
        extentOffset: 11,
      );

      final linkBtn = find.text('🔗 Link Log');
      await tester.ensureVisible(linkBtn);
      await tester.pumpAndSettle();
      await tester.tap(linkBtn);
      await tester.pumpAndSettle();

      expect(find.text('LINK CODEX LOG'), findsOneWidget);
      await tester.tap(find.text('The Lantern-Bearer of Kemet'));
      await tester.pumpAndSettle();

      expect(
        fieldWidget.controller!.text,
        '[link=entities:seed_ent_001]EXAMPLE 111[/link]',
      );

      // Toggle Preview and confirm rich text renders cleanly without raw markup tags
      final previewBtn = find.text('Preview');
      await tester.ensureVisible(previewBtn);
      await tester.pumpAndSettle();
      await tester.tap(previewBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('EXAMPLE 111'), findsOneWidget);
      expect(find.textContaining('[link='), findsNothing);
    },
  );

  testWidgets(
    'ReaderScreen displays log description, reveals redacted text on tap, and opens hyperlinked Entities log',
    (tester) async {
      final linkedArtifact = Artifact(
        id: 'art_link_test',
        artifactNumber: 901,
        title: 'The Lantern Ledger',
        description:
            'Cross-referenced account documenting Entity ENT-001 in the outer ruins.',
        anomalyClass: AnomalyClass.cursed,
        historicalOrigin: 'Ancient Egypt',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Recovered at dusk.',
        clairvoyanceName: 'Scribe_One',
        chapterContent:
            'Hidden truth: [fx=redacted]Vault Seven[/fx]\n\n'
            '[link=entities:seed_ent_001]EXAMPLE 111[/link]',
        authorId: 'u_scribe',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_reader',
                  displayName: 'Seer_Link',
                  email: 'link@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            loreDivisionEntriesProvider(ArchiveDivision.entities).overrideWith(
              (ref) => Stream.value([
                testLore(
                  id: 'seed_ent_001',
                  division: ArchiveDivision.entities,
                  number: 1,
                  title: 'The Lantern-Bearer of Kemet',
                ),
              ]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: linkedArtifact),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('LOG DESCRIPTION'), findsOneWidget);
      expect(
        find.text(
          'Cross-referenced account documenting Entity ENT-001 in the outer ruins.',
        ),
        findsOneWidget,
      );

      // Tap redacted text to reveal
      final redactedFinder = find.text('Vault Seven');
      await tester.ensureVisible(redactedFinder);
      await tester.pumpAndSettle();
      await tester.tap(redactedFinder);
      await tester.pumpAndSettle();

      // Tap hyperlinked EXAMPLE 111 -> opens LoreEntryDetailScreen for ENT-001
      final linkFinder = find.textContaining('EXAMPLE 111');
      await tester.ensureVisible(linkFinder);
      await tester.pumpAndSettle();
      await tester.tap(linkFinder);
      await tester.pumpAndSettle();

      expect(find.byType(LoreEntryDetailScreen), findsOneWidget);
      expect(find.text('The Lantern-Bearer of Kemet'), findsOneWidget);
    },
  );

  testWidgets(
    'StudioWizardScreen supports custom dynamic Era, section reordering, single font/size, and stacked effects',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_dyn',
                  displayName: 'Scribe_Dyn',
                  email: 'dyn@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([_sampleArtifact()]),
            ),
            loreDivisionEntriesProvider(ArchiveDivision.entities).overrideWith(
              (ref) => Stream.value([
                testLore(
                  id: 'seed_ent_001',
                  division: ArchiveDivision.entities,
                  number: 1,
                  title: 'The Lantern-Bearer of Kemet',
                ),
              ]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dynamic Era: enter arbitrary location & verify quick-fill chips exist
      final eraField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('1920s London') ?? false),
      );
      await tester.enterText(eraField, '1920s Arkham');
      await tester.pumpAndSettle();
      expect(find.text('1920s Arkham'), findsOneWidget);
      expect(find.widgetWithText(CodexChip, 'Ancient Egypt'), findsOneWidget);

      // Reorder: Move Description down below Relic illustration
      expect(find.text('1 · Description'), findsOneWidget);
      expect(find.text('2 · Relic illustration'), findsOneWidget);
      final moveDescDown = find.byTooltip('Move Description down');
      await tester.ensureVisible(moveDescDown);
      await tester.pumpAndSettle();
      await tester.tap(moveDescDown);
      await tester.pumpAndSettle();
      expect(find.text('1 · Relic illustration'), findsOneWidget);
      expect(find.text('2 · Description'), findsOneWidget);

      // Select prose in Discoverer POV chapter and apply Font (Cinzel -> Mono) + Size + Stacked Effects
      final chapterField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('first person') ?? false),
      );
      await tester.ensureVisible(chapterField);
      await tester.pumpAndSettle();
      await tester.enterText(chapterField, 'Eldritch Sign');
      await tester.pumpAndSettle();

      final ctrl = tester.widget<TextField>(chapterField).controller!;
      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 13);

      // Apply Cinzel, then switch to Mono -> must replace, never stack 2 fonts
      await tester.ensureVisible(find.text('Font'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Font'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cinzel'));
      await tester.pumpAndSettle();
      expect(ctrl.text, '[font=cinzel]Eldritch Sign[/font]');

      await tester.tap(find.text('Font'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mono'));
      await tester.pumpAndSettle();
      expect(ctrl.text, '[font=mono]Eldritch Sign[/font]');

      // Apply Size Large
      await tester.tap(find.text('Size'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Large'));
      await tester.pumpAndSettle();
      expect(ctrl.text, '[font=mono][size=lg]Eldritch Sign[/size][/font]');

      // Stack Arcane Glow + Glitch via multi-select Effects dialog
      await tester.tap(find.text('✦ Effects'));
      await tester.pumpAndSettle();
      expect(find.text('STACK TEXT EFFECTS'), findsOneWidget);
      for (final chipName in const ['Arcane Glow', 'Glitch']) {
        final chip = find.widgetWithText(CodexChip, chipName);
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Effects'));
      await tester.pumpAndSettle();

      expect(
        ctrl.text,
        '[font=mono][size=lg][fx=glow,glitch]Eldritch Sign[/fx][/size][/font]',
      );
    },
  );

  testWidgets(
    'ReaderScreen respects custom sectionOrder & stacked effects, and Archive shows dynamic custom Era chips',
    (tester) async {
      final customOrdered = Artifact(
        id: 'art_custom_order',
        artifactNumber: 902,
        title: 'The Inverted Chronometer',
        description: 'Description placed last by author.',
        anomalyClass: AnomalyClass.cursed,
        historicalOrigin: 'Victorian Whitechapel',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Recovered inside a sealed clock tower.',
        clairvoyanceName: 'Scribe_Dyn',
        chapterContent:
            '[font=cinzel][size=lg][fx=glow,glitch,shake]Time bends here.[/fx][/size][/font]',
        sectionOrder: const [
          ArtifactSection.chapter,
          ArtifactSection.recovery,
          ArtifactSection.illustration,
          ArtifactSection.description,
        ],
        authorId: 'u_dyn',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_r2',
                  displayName: 'Seer_Order',
                  email: 'order@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: customOrdered),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chapterY = tester.getTopLeft(find.text('Time bends here.')).dy;
      final recoveryY =
          tester.getTopLeft(find.text('ADVENTURER RECOVERY LOG')).dy;
      final descY = tester.getTopLeft(find.text('LOG DESCRIPTION')).dy;
      expect(chapterY, lessThan(recoveryY));
      expect(recoveryY, lessThan(descY));
    },
  );

  testWidgets(
    'ArtifactsArchivePage dynamically exposes custom Eras from approved artifacts',
    (tester) async {
      final customEraArtifact = _sampleArtifact(
        id: 'art_custom_era',
        number: 903,
        title: 'Clockwork Compass of Whitechapel',
        origin: 'Victorian Whitechapel',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([customEraArtifact]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: ArtifactsArchivePage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final eraDropdown = find.byKey(const ValueKey('archive_era_dropdown'));
      expect(eraDropdown, findsOneWidget);
      await tester.tap(eraDropdown);
      await tester.pumpAndSettle();
      expect(find.text('Victorian Whitechapel'), findsOneWidget);
      await tester.tap(find.text('Victorian Whitechapel'));
      await tester.pumpAndSettle();
      expect(find.text('Era: Victorian Whitechapel'), findsOneWidget);
    },
  );

  testWidgets(
    'Transcribe Effects picker stacks Jumbled + Crimson Stain + Ethereal Drift and Reader obscures scrambled words permanently',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_jumb',
                  displayName: 'Scribe_Jumb',
                  email: 'jumb@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chapterField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('first person') ?? false),
      );
      await tester.ensureVisible(chapterField);
      await tester.pumpAndSettle();
      await tester.enterText(chapterField, 'Secret Name');
      await tester.pumpAndSettle();

      final ctrl = tester.widget<TextField>(chapterField).controller!;
      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 11);

      await tester.ensureVisible(find.text('✦ Effects'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('✦ Effects'));
      await tester.pumpAndSettle();

      for (final chipName in const ['Jumbled', 'Ethereal Drift', 'Crimson Stain']) {
        final chip = find.widgetWithText(CodexChip, chipName);
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Effects'));
      await tester.pumpAndSettle();

      expect(
        ctrl.text,
        '[fx=scramble,drift,crimson]Secret Name[/fx]',
      );

      // ReaderScreen renders scrambled glyphs permanently (original plaintext never shown)
      final scrambledArt = Artifact(
        id: 'art_jumbled',
        artifactNumber: 904,
        title: 'The Cipher Tablet',
        description: 'Contains obscured script.',
        anomalyClass: AnomalyClass.cursed,
        historicalOrigin: 'Mesopotamia',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Recovered.',
        clairvoyanceName: 'Scribe_Jumb',
        chapterContent:
            '[font=cinzel][fx=scramble,drift,pulse,crossed,crimson]Secret Name[/fx][/font]',
        authorId: 'u_jumb',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_r3',
                  displayName: 'Seer_Cipher',
                  email: 'cipher@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: scrambledArt),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Secret Name'), findsNothing);
    },
  );

  testWidgets(
    'ChapterComposer Color painter and static effects stack cleanly and render in ReaderScreen',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_paint',
                  displayName: 'Scribe_Paint',
                  email: 'paint@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chapterField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('first person') ?? false),
      );
      await tester.ensureVisible(chapterField);
      await tester.pumpAndSettle();
      await tester.enterText(chapterField, 'Painted Ink');
      await tester.pumpAndSettle();

      final ctrl = tester.widget<TextField>(chapterField).controller!;
      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 11);

      // Paint Sage (#6FAE7A), then switch to Violet (#A679CF) without stacking
      await tester.ensureVisible(find.text('🎨 Color'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('🎨 Color'));
      await tester.pumpAndSettle();
      expect(find.text('PAINT TEXT COLOR'), findsOneWidget);
      await tester.tap(find.widgetWithText(CodexChip, 'Sage'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Color'));
      await tester.pumpAndSettle();
      expect(ctrl.text, '[color=#6FAE7A]Painted Ink[/color]');

      await tester.tap(find.text('🎨 Color'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CodexChip, 'Violet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Color'));
      await tester.pumpAndSettle();
      expect(ctrl.text, '[color=#A679CF]Painted Ink[/color]');

      // Stack static effects (Bold Ink + Gilded Highlight + Wide Spacing)
      await tester.tap(find.text('✦ Effects'));
      await tester.pumpAndSettle();
      expect(find.text('STATIC EFFECTS'), findsOneWidget);
      expect(find.text('DYNAMIC & CIPHER EFFECTS'), findsOneWidget);
      await tester.tap(find.widgetWithText(CodexChip, 'Bold Ink'));
      await tester.tap(find.widgetWithText(CodexChip, 'Gilded Highlight'));
      await tester.tap(find.widgetWithText(CodexChip, 'Wide Spacing'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Effects'));
      await tester.pumpAndSettle();

      expect(
        ctrl.text,
        '[color=#A679CF][fx=bold,highlight,spaced]Painted Ink[/fx][/color]',
      );

      // Verify ReaderScreen renders painted color and static effects
      final paintedArtifact = Artifact(
        id: 'art_painted',
        artifactNumber: 905,
        title: 'The Gilded Palette',
        description: 'Demonstrates painted ink and static effects.',
        anomalyClass: AnomalyClass.beneficial,
        historicalOrigin: 'Athens',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Recovered.',
        clairvoyanceName: 'Scribe_Paint',
        chapterContent: ctrl.text,
        authorId: 'u_paint',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_r4',
                  displayName: 'Seer_Paint',
                  email: 'rpaint@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: paintedArtifact),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Painted Ink'), findsOneWidget);
      expect(find.textContaining('[color='), findsNothing);
    },
  );

  testWidgets(
    'ChapterComposer stacks new dynamic/cipher effects and Reader deciphers Runic & Morse on tap',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_ciph',
                  displayName: 'Scribe_Ciph',
                  email: 'ciph@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chapterField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('first person') ?? false),
      );
      await tester.ensureVisible(chapterField);
      await tester.pumpAndSettle();
      await tester.enterText(chapterField, 'Gate Key');
      await tester.pumpAndSettle();

      final ctrl = tester.widget<TextField>(chapterField).controller!;
      ctrl.selection = const TextSelection(baseOffset: 0, extentOffset: 8);

      await tester.ensureVisible(find.text('✦ Effects'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('✦ Effects'));
      await tester.pumpAndSettle();

      for (final chipName in const ['Ripple Wave', 'Prismatic Veil', 'Runic Cipher']) {
        final chip = find.widgetWithText(CodexChip, chipName);
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Effects'));
      await tester.pumpAndSettle();

      expect(ctrl.text, '[fx=wave,prismatic,runic]Gate Key[/fx]');

      // Verify ReaderScreen shows Runic & Signal ciphers obscured first, then reveals on tap
      final cipherArt = Artifact(
        id: 'art_ciphers',
        artifactNumber: 906,
        title: 'The Cipher Vault',
        description: 'Contains runic and morse seals.',
        anomalyClass: AnomalyClass.cursed,
        historicalOrigin: 'Rome',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Recovered.',
        clairvoyanceName: 'Scribe_Ciph',
        chapterContent:
            '[fx=runic]Gate Key[/fx]\n\n[fx=morse]SOS[/fx]\n\n[fx=caesar,wave,flicker,breathe,prismatic]Echo[/fx]',
        authorId: 'u_ciph',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_r5',
                  displayName: 'Seer_Ciph',
                  email: 'rciph@codex.org',
                  createdAt: DateTime(2026),
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: cipherArt),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Runic and Morse start obscured until tapped
      expect(find.text('Gate Key'), findsNothing);
      expect(find.text('SOS'), findsNothing);
      expect(find.text('··· −−− ···'), findsOneWidget);

      await tester.tap(find.text('··· −−− ···'));
      await tester.pumpAndSettle();
      expect(find.text('SOS'), findsOneWidget);
    },
  );

  testWidgets(
    'Sanctum renders Seeker Profile without View Codex Introduction, opens Settings for Archive Appearance, and edits display name',
    (tester) async {
      final overseer = AppUser(
        uid: 'u_overseer',
        displayName: 'Archivist_Kael',
        email: 'kael@codex.org',
        role: UserRole.admin,
        inUniverseRole: 'The Seeker', // stale sign-up title should resolve to The Overseer
        truthPoints: 42,
        createdAt: DateTime(2026, 3, 10),
      );

      final pendingTwo = [
        _sampleArtifact(id: 'p1', title: 'Pending One'),
        _sampleArtifact(id: 'p2', title: 'Pending Two'),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(overseer)),
            authorSubmissionsProvider.overrideWith(
              (ref) => Stream.value([_sampleArtifact()]),
            ),
            pendingArtifactsProvider.overrideWith(
              (ref) => Stream.value(pendingTwo),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Scaffold(body: SanctumScreen(onShowLanding: () {})),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Profile hero, dynamic Level 5 title, stats strip, Council pending badge, and Settings row
      expect(find.text('Archivist_Kael'), findsOneWidget);
      expect(find.text('The Overseer · Level 5'), findsOneWidget);
      expect(find.text('Truth Points'), findsOneWidget);
      expect(find.text('✦ 42'), findsOneWidget);
      expect(find.text('Vault Saves'), findsOneWidget);
      expect(find.text('Transcriptions'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('Open Council Chamber'), findsOneWidget);
      expect(find.text('2 pending'), findsOneWidget);
      expect(
        find.text('2 pending submissions awaiting review'),
        findsOneWidget,
      );

      // Removed View Codex Introduction & inline Archive Appearance
      expect(find.text('View Codex Introduction'), findsNothing);
      expect(find.text('Archive Appearance'), findsNothing);

      // Edit display name dialog
      await tester.tap(find.byTooltip('Edit display name'));
      await tester.pumpAndSettle();
      expect(find.text('EDIT SEEKER NAME'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Kael_Prime');
      await tester.tap(find.text('Save Name'));
      await tester.pumpAndSettle();
      expect(find.text('Display name updated to Kael_Prime'), findsOneWidget);

      // Navigate into Settings and verify Archive Appearance + Council GitHub Config
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.byType(SanctumSettingsScreen), findsOneWidget);
      expect(find.text('Archive Appearance'), findsOneWidget);
      expect(find.text('Reader Typography'), findsOneWidget);
      expect(find.text('GitHub Relic Repository Config'), findsOneWidget);

      await tester.tap(find.text('‹ Sanctum'));
      await tester.pumpAndSettle();
      expect(find.byType(SanctumSettingsScreen), findsNothing);
    },
  );

  testWidgets(
    'CouncilScreen opens full ReaderScreen when pressing a pending story and toggles Review controls',
    (tester) async {
      final pendingStory = Artifact(
        id: 'pending_rich',
        title: 'The Crimson Pendulum',
        description: 'Submitted anomaly awaiting Council review.',
        anomalyClass: AnomalyClass.cursed,
        historicalOrigin: '1920s Vienna',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Recovered from clockmaker cellar.',
        clairvoyanceName: 'Scribe_Pendulum',
        chapterContent:
            '[color=#D2A94C][fx=glow]Swinging above the floor.[/fx][/color]',
        sectionOrder: const [
          ArtifactSection.chapter,
          ArtifactSection.description,
          ArtifactSection.recovery,
          ArtifactSection.illustration,
        ],
        authorId: 'u_scribe',
        status: ArtifactStatus.pending,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_admin',
                  displayName: 'Overseer',
                  email: 'overseer@codex.org',
                  role: UserRole.admin,
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            pendingArtifactsProvider.overrideWith(
              (ref) => Stream.value([pendingStory]),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tapping Review expands moderation controls
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      expect(find.text('Official artifact number'), findsOneWidget);
      expect(find.text('Approve'), findsOneWidget);

      // Tapping the story opens ReaderScreen so Admin can experience the full submission
      await tester.tap(find.text('The Crimson Pendulum'));
      await tester.pumpAndSettle();

      expect(find.byType(ReaderScreen), findsOneWidget);
      expect(find.text('‹ Council'), findsOneWidget);
      expect(find.text('Pending review'), findsOneWidget);
      expect(find.text('Swinging above the floor.'), findsOneWidget);
      expect(find.text('LOG DESCRIPTION'), findsOneWidget);
      expect(find.text('ADVENTURER RECOVERY LOG'), findsOneWidget);
      expect(find.text('Rate this chapter'), findsNothing);

      await tester.tap(find.text('‹ Council'));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderScreen), findsNothing);
      expect(find.text('THE COUNCIL'), findsOneWidget);
    },
  );

  testWidgets(
    'CouncilScreen surfaces pending stream errors with Retry instead of showing Pending (0)',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_admin',
                  displayName: 'Overseer',
                  email: 'overseer@codex.org',
                  role: UserRole.admin,
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            pendingArtifactsProvider.overrideWith(
              (ref) => Stream.error(StateError('permission-denied')),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Unable to load Council queue:'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('↻ Refresh'), findsOneWidget);
      expect(find.text('No pending submissions.'), findsNothing);
    },
  );

  testWidgets(
    'CouncilScreen allows Admin to retract, reject, or permanently delete published approved artifacts',
    (tester) async {
      final fakeFirestore = _FakeCouncilFirestoreService();
      final approvedStory = Artifact(
        id: 'approved_test',
        artifactNumber: 1111,
        title: 'Published Test Log',
        anomalyClass: AnomalyClass.harmless,
        historicalOrigin: 'First Age',
        discovererPerspective: 'Witness',
        adventurerRecoveryNote: 'Catalogued.',
        clairvoyanceName: 'Scribe_One',
        chapterContent: 'Approved chronicle body.',
        authorId: 'u_scribe',
        status: ArtifactStatus.approved,
        isOfficialCanon: true,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFirestore),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_admin',
                  displayName: 'Overseer',
                  email: 'overseer@codex.org',
                  role: UserRole.admin,
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            pendingArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([approvedStory]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Published (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Published Test Log'), findsOneWidget);

      await tester.tap(find.text('Retract'));
      await tester.pumpAndSettle();
      expect(find.text('Return to Pending'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);
      expect(find.text('Delete permanently'), findsOneWidget);

      await tester.tap(find.text('Return to Pending'));
      await tester.pumpAndSettle();
      expect(fakeFirestore.retractedIds, ['approved_test']);
      expect(find.text('Retracted to pending queue'), findsOneWidget);

      await tester.tap(find.text('Retract'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reject'));
      await tester.pumpAndSettle();
      expect(fakeFirestore.rejectedIds, ['approved_test']);

      await tester.tap(find.text('Retract'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete permanently'));
      await tester.pumpAndSettle();
      expect(find.text('Delete published artifact?'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(fakeFirestore.deletedIds, ['approved_test']);
    },
  );

  testWidgets(
    'CouncilScreen auto-increments official artifact numbers from 0001 and reserves 0000 for important lore',
    (tester) async {
      final fakeFirestore = _FakeCouncilFirestoreService();
      final existingPublished = Artifact(
        id: 'pub_1',
        artifactNumber: 1,
        title: 'First Published Log',
        anomalyClass: AnomalyClass.harmless,
        historicalOrigin: 'First Age',
        discovererPerspective: 'Witness',
        adventurerRecoveryNote: 'Catalogued.',
        clairvoyanceName: 'Scribe_One',
        chapterContent: 'Approved body.',
        authorId: 'u_scribe',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );
      final pendingLog = Artifact(
        id: 'pend_2',
        title: 'Dracula Tome',
        anomalyClass: AnomalyClass.beneficial,
        historicalOrigin: 'Modern Era',
        discovererPerspective: 'Witness',
        adventurerRecoveryNote: 'Recovered.',
        clairvoyanceName: 'Scribe_Two',
        chapterContent: 'Nightmare entry.',
        authorId: 'u_scribe',
        status: ArtifactStatus.pending,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFirestore),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_admin',
                  displayName: 'Overseer',
                  email: 'overseer@codex.org',
                  role: UserRole.admin,
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            pendingArtifactsProvider.overrideWith(
              (ref) => Stream.value([pendingLog]),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([existingPublished]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();

      // Next incremental number skips already-published [0001] -> pre-fills 0002
      final numberField = tester.widget<TextField>(find.byType(TextField).last);
      expect(numberField.controller!.text, '0002');

      // Typing 0000 without Reserve toggle blocks accidental use
      await tester.enterText(find.byType(TextField).last, '0000');
      await tester.ensureVisible(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('0000 is reserved for important lore logs'),
        findsOneWidget,
      );
      expect(fakeFirestore.approvedNumbers, isEmpty);

      // Tapping Reserve 0000 (Lore) assigns 0000 and approves cleanly
      await tester.ensureVisible(find.text('Reserve 0000 (Lore)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reserve 0000 (Lore)'));
      await tester.pumpAndSettle();
      expect(find.text('Important Lore [0000] ✓'), findsOneWidget);
      expect(numberField.controller!.text, '0000');

      await tester.ensureVisible(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(fakeFirestore.approvedNumbers, [0]);
      expect(fakeFirestore.approvedCanonFlags, [true]);
    },
  );

  testWidgets(
    'CouncilScreen & StudioWizardScreen support Realm, Group of Interest, and Entities with 0001 increment, 0000 reserve, and retraction',
    (tester) async {
      final fakeFirestore = _FakeCouncilFirestoreService();
      final pendingRealm = LoreEntry(
        id: 'pend_rlm',
        division: ArchiveDivision.realms,
        entryCode: 'PENDING',
        title: 'The Whispering Steppe',
        classification: 'Fractured',
        originOrDomain: 'Outer Rim',
        summary: 'A windswept threshold.',
        dossierContent: 'Full realm dossier.',
        status: ArtifactStatus.pending,
        updatedAt: DateTime(2026),
      );
      final publishedRealm = LoreEntry(
        id: 'pub_rlm_1',
        division: ArchiveDivision.realms,
        entryNumber: 1,
        entryCode: 'RLM-0001',
        title: 'Ashen Horizon',
        classification: 'Stable',
        originOrDomain: 'Core Layer',
        summary: 'Stabilized meridian.',
        dossierContent: 'Published realm body.',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );
      final pendingGoi = LoreEntry(
        id: 'pend_goi',
        division: ArchiveDivision.groupsOfInterest,
        entryCode: 'PENDING',
        title: 'The Salt Archivists',
        classification: 'Allied',
        originOrDomain: 'Mediterranean',
        summary: 'Allied beacon order.',
        dossierContent: 'GOI dossier body.',
        status: ArtifactStatus.pending,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFirestore),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_admin',
                  displayName: 'Overseer',
                  email: 'overseer@codex.org',
                  role: UserRole.admin,
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            pendingArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            pendingLoreEntriesProvider(ArchiveDivision.realms).overrideWith(
              (ref) => Stream.value([pendingRealm]),
            ),
            liveApprovedLoreEntriesProvider(ArchiveDivision.realms)
                .overrideWith((ref) => Stream.value([publishedRealm])),
            pendingLoreEntriesProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value([pendingGoi])),
            liveApprovedLoreEntriesProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value(const [])),
            pendingLoreEntriesProvider(ArchiveDivision.entities).overrideWith(
              (ref) => Stream.value(const []),
            ),
            liveApprovedLoreEntriesProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Realm division -> pre-fills next incremental number 0002 (RLM-0002)
      await tester.tap(find.textContaining('❖ Realm'));
      await tester.pumpAndSettle();
      expect(find.text('The Whispering Steppe'), findsOneWidget);

      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      final realmField = tester.widget<TextField>(find.byType(TextField).last);
      expect(realmField.controller!.text, '0002');

      // Reserve 0000 for important Realm lore log and approve as RLM-0000
      await tester.tap(find.text('Reserve 0000 (Lore)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(fakeFirestore.approvedLoreCodes, ['RLM-0000']);

      // Published tab supports retracting approved Realm back to Pending
      await tester.tap(find.text('Published (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retract'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Return to Pending'));
      await tester.pumpAndSettle();
      expect(fakeFirestore.retractedLoreIds, [(ArchiveDivision.realms, 'pub_rlm_1')]);

      // Group of Interest with 0 published starts increment at 0001
      await tester.tap(find.textContaining('⚐ Group of Interest'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      final goiField = tester.widget<TextField>(find.byType(TextField).last);
      expect(goiField.controller!.text, '0001');
      await tester.ensureVisible(find.text('Approve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(fakeFirestore.approvedLoreCodes, ['RLM-0000', 'GOI-0001']);
    },
  );

  testWidgets(
    'StudioWizardScreen switches to Entities division and submits a LoreEntry for Council review',
    (tester) async {
      final fakeFirestore = _FakeCouncilFirestoreService();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFirestore),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_scribe',
                  displayName: 'Archivist_Scribe',
                  email: 'scribe@codex.org',
                  role: UserRole.author,
                  createdAt: DateTime(2026),
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('◈ Entities'));
      await tester.pumpAndSettle();

      expect(find.text('Entities title'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter entities name...'),
        'The Veil-Walker',
      );
      final elChip = find.text('Elusive');
      await tester.ensureVisible(elChip);
      await tester.pumpAndSettle();
      await tester.tap(elChip);
      await tester.pumpAndSettle();
      final originField = find.widgetWithText(
        TextField,
        'Enter observed domain...',
      );
      await tester.ensureVisible(originField);
      await tester.enterText(originField, 'Ash Corridors');
      final summaryField = find.widgetWithText(
        TextField,
        'Concise summary shown in the Archive index…',
      );
      await tester.ensureVisible(summaryField);
      await tester.enterText(summaryField, 'Silent silhouette seen near vaults.');

      final composerField = find.descendant(
        of: find.byType(ChapterComposer),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(composerField);
      await tester.enterText(composerField, 'Witnessed walking past Layer IV.');

      final submitBtn = find.text('Submit for review');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeFirestore.savedLoreSubmissions, hasLength(1));
      final saved = fakeFirestore.savedLoreSubmissions.single;
      expect(saved.division, ArchiveDivision.entities);
      expect(saved.title, 'The Veil-Walker');
      expect(saved.classification, 'Elusive');
      expect(saved.originOrDomain, 'Ash Corridors');
      expect(saved.status, ArtifactStatus.pending);
    },
  );

  testWidgets(
    'Authors can edit published logs with separate plain-text Memorandum boxes routed through Council and shown as distinct boxes to readers',
    (tester) async {
      final fakeFirestore = _FakeCouncilFirestoreService();
      final publishedArtifact = Artifact(
        id: 'pub_art_memo',
        artifactNumber: 1,
        title: 'Clockwork Compendium',
        description: 'Initial brass gear manual.',
        anomalyClass: AnomalyClass.beneficial,
        historicalOrigin: 'Athens',
        discovererPerspective: 'Witness',
        adventurerRecoveryNote: 'Recovered dry.',
        clairvoyanceName: 'Scribe_Author',
        chapterContent: 'Original chronicle.',
        authorId: 'u_author',
        status: ArtifactStatus.approved,
        isOfficialCanon: true,
        updatedAt: DateTime(2026),
      );
      final publishedRealm = LoreEntry(
        id: 'pub_rlm_memo',
        division: ArchiveDivision.realms,
        entryNumber: 1,
        entryCode: 'RLM-0001',
        title: 'Veiled Steppe',
        classification: 'Stable',
        originOrDomain: 'Layer II',
        summary: 'Open plateau.',
        dossierContent: 'Base survey.',
        memorandums: const [
          'Agent Vesper Interview: Witnesses observed dawn mirages.',
          'The Sages Research Update: Containment perimeter expanded.',
        ],
        authorId: 'u_author',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );

      // 1. TranscribeScreen allows editing published logs & stages pending revision
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_transcribe_rev'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFirestore),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_author',
                  displayName: 'Scribe_Author',
                  email: 'author@codex.org',
                  role: UserRole.author,
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            authorSubmissionsProvider.overrideWith(
              (ref) => Stream.value([publishedArtifact]),
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.realms).overrideWith(
              (ref) => Stream.value([publishedRealm]),
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value(const [])),
            authorLoreSubmissionsProvider(ArchiveDivision.entities).overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: TranscribeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Edit button visible for both Published Artifact and Published Realm
      expect(find.text('Edit'), findsNWidgets(2));
      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();

      expect(find.text('SUBMIT REVISION'), findsOneWidget);
      expect(find.text('Save draft'), findsNothing);

      // Add two separate plain-text Memorandum boxes
      final addMemoBtn = find.text('＋ Add Memorandum');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(addMemoBtn);
      await tester.pumpAndSettle();
      await tester.tap(addMemoBtn);
      await tester.pumpAndSettle();
      await tester.tap(addMemoBtn);
      await tester.pumpAndSettle();

      expect(find.text('MEMORANDUM 01'), findsOneWidget);
      expect(find.text('MEMORANDUM 02'), findsOneWidget);

      final memoHint =
          'Enter agent report, interview transcript, The Sages research update, or status note…';
      final memoFields = find.widgetWithText(TextField, memoHint);
      await tester.ensureVisible(memoFields.at(0));
      await tester.enterText(
        memoFields.at(0),
        'Agent Interview: Keeper heard ticking at midnight.',
      );
      await tester.ensureVisible(memoFields.at(1));
      await tester.enterText(
        memoFields.at(1),
        'The Sages Research: Extended scope to surrounding ruins.',
      );

      final submitRevBtn = find.text('Submit revision for review');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitRevBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitRevBtn);
      await tester.pumpAndSettle();

      expect(fakeFirestore.submittedArtifactRevisions, hasLength(1));
      final revArt = fakeFirestore.submittedArtifactRevisions.single;
      expect(revArt.status, ArtifactStatus.approved);
      expect(revArt.memorandums, [
        'Agent Interview: Keeper heard ticking at midnight.',
        'The Sages Research: Extended scope to surrounding ruins.',
      ]);

      // 2. CouncilScreen previews and rejects/approves the staged revision,
      // and ReaderScreen / LoreEntryDetailScreen render each memorandum in its own box.
      final stagedArtifact = publishedArtifact.copyWith(
        hasPendingRevision: true,
        pendingRevision: revArt.toRevisionPayload(),
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_council_rev'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFirestore),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(
                AppUser(
                  uid: 'u_admin',
                  displayName: 'Overseer',
                  email: 'overseer@codex.org',
                  role: UserRole.admin,
                  createdAt: DateTime(2026),
                ),
              ),
            ),
            pendingArtifactsProvider.overrideWith(
              (ref) => Stream.value([stagedArtifact]),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([publishedArtifact]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Revision · [0001]'), findsOneWidget);
      await tester.tap(find.text('Clockwork Compendium'));
      await tester.pumpAndSettle();

      expect(find.byType(ReaderScreen), findsOneWidget);
      expect(find.text('MEMORANDUMS'), findsOneWidget);
      expect(find.text('MEMORANDUM 01'), findsOneWidget);
      expect(find.text('MEMORANDUM 02'), findsOneWidget);
      expect(
        find.text('Agent Interview: Keeper heard ticking at midnight.'),
        findsOneWidget,
      );
      expect(
        find.text('The Sages Research: Extended scope to surrounding ruins.'),
        findsOneWidget,
      );

      await tester.tap(find.text('‹ Council'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Review'));
      await tester.pumpAndSettle();
      final rejectBtn = find.text('Reject');
      await tester.ensureVisible(rejectBtn);
      await tester.pumpAndSettle();
      await tester.tap(rejectBtn);
      await tester.pumpAndSettle();
      expect(fakeFirestore.rejectedArtifactRevisionIds, ['pub_art_memo']);

      // 3. LoreEntryDetailScreen also renders Memorandums as distinct boxes
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_lore_memo_detail'),
          overrides: [firebaseReadyProvider.overrideWith((ref) => false)],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: LoreEntryDetailScreen(entry: publishedRealm),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('MEMORANDUMS'), findsOneWidget);
      expect(find.text('MEMORANDUM 01'), findsOneWidget);
      expect(find.text('MEMORANDUM 02'), findsOneWidget);
    },
  );

  testWidgets(
    'Authors can customize page surroundings in StudioWizardScreen and readers can toggle Scene in ReaderScreen & LoreEntryDetailScreen',
    (tester) async {
      final fakeFirestore = _FakeCouncilFirestoreService();
      final author = AppUser(
        uid: 'u_scene_author',
        displayName: 'Scene_Scribe',
        email: 'scene@codex.org',
        role: UserRole.author,
        createdAt: DateTime(2026),
      );

      final publishedArtifact = _sampleArtifact(
        id: 'art_scene',
        title: 'Lantern of Ash',
      ).copyWith(
        description: 'A glowing ash lantern.',
        authorId: 'u_scene_author',
        status: ArtifactStatus.approved,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFirestore),
            currentUserProvider.overrideWith((ref) => Stream.value(author)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: StudioWizardScreen(initialArtifact: publishedArtifact),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PAGE SURROUNDING & ATMOSPHERE'), findsOneWidget);

      final crimsonChip = find.text('Crimson Crypt');
      await tester.ensureVisible(crimsonChip);
      await tester.pumpAndSettle();
      await tester.tap(crimsonChip);
      await tester.pumpAndSettle();

      final customizeBtn = find.text('Customize');
      await tester.ensureVisible(customizeBtn);
      await tester.pumpAndSettle();
      await tester.tap(customizeBtn);
      await tester.pumpAndSettle();

      expect(find.text('Fill Mode'), findsOneWidget);
      expect(find.text('Animated Atmosphere'), findsOneWidget);
      expect(find.text('Dossier Box & Card Styling'), findsOneWidget);
      expect(find.text('Box Fill'), findsOneWidget);
      expect(find.text('Box Accent'), findsOneWidget);
      expect(find.text('Box Text'), findsOneWidget);
      expect(find.text('Box Opacity'), findsOneWidget);
      expect(find.text('Border Opacity'), findsOneWidget);

      final runicChip = find.text('Runic Rings');
      await tester.ensureVisible(runicChip);
      await tester.pumpAndSettle();
      await tester.tap(runicChip);
      await tester.pumpAndSettle();

      final submitRevBtn = find.text('Submit revision for review');
      await tester.ensureVisible(submitRevBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitRevBtn);
      await tester.pumpAndSettle();

      expect(fakeFirestore.submittedArtifactRevisions, hasLength(1));
      final savedStyle =
          fakeFirestore.submittedArtifactRevisions.single.backdropStyle;
      expect(savedStyle, isNotNull);
      expect(savedStyle!.isCustomized, isTrue);
      expect(savedStyle.effect, CodexBackdropEffect.runicRings);

      final styledArtifact = publishedArtifact.copyWith(
        backdropStyle: savedStyle,
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_reader_scene'),
          overrides: [firebaseReadyProvider.overrideWith((ref) => false)],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: styledArtifact),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CodexBackdropScope), findsOneWidget);
      expect(find.text('✦ Scene'), findsOneWidget);

      await tester.tap(find.text('✦ Scene'));
      await tester.pumpAndSettle();
      expect(find.byType(CodexBackdropScope), findsNothing);

      await tester.tap(find.text('✦ Scene'));
      await tester.pumpAndSettle();
      expect(find.byType(CodexBackdropScope), findsOneWidget);

      final styledRealm = LoreEntry(
        id: 'realm_scene_1',
        division: ArchiveDivision.realms,
        entryCode: 'RLM-0001',
        title: 'Sunken Observatory',
        classification: 'Veiled',
        originOrDomain: 'Deep Trench',
        summary: 'Submerged dome of brass.',
        dossierContent: 'Stars still reflect below the waves.',
        backdropStyle: CodexBackdropStyle.fromPreset(
          CodexBackdropPreset.astralObservatory,
        ),
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_lore_scene'),
          overrides: [firebaseReadyProvider.overrideWith((ref) => false)],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: LoreEntryDetailScreen(entry: styledRealm),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CodexBackdropScope), findsOneWidget);
      expect(find.text('✦ Scene'), findsOneWidget);
    },
  );

  testWidgets(
    'buildCodexSlideRoute renders cached arcane page-turn transition across push & pop without stalling',
    (tester) async {
      PageTransitionCache.warmUp(CodexPalette.dark);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: false),
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: CodexButton(
                    label: 'Turn Page',
                    onTap: () => Navigator.of(context).push(
                      buildCodexSlideRoute(
                        Scaffold(
                          body: Center(
                            child: CodexButton(
                              label: 'Close Leaf',
                              onTap: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Turn Page'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 140));

      expect(find.byType(CodexPageTurnTransition), findsWidgets);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ArcaneEdgeShimmerPainter,
        ),
        findsWidgets,
      );
      expect(PageTransitionCache.isWarmedFor(CodexThemeMode.dark), isTrue);

      await tester.pumpAndSettle();
      expect(find.text('Close Leaf'), findsOneWidget);
      final settledDx = tester.getTopLeft(find.text('Close Leaf')).dx;

      await tester.tap(find.text('Close Leaf'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byType(CodexPageTurnTransition), findsWidgets);
      expect(tester.getTopLeft(find.text('Close Leaf')).dx, greaterThan(settledDx));

      await tester.pumpAndSettle();
      expect(find.text('Turn Page'), findsOneWidget);

      PageTransitionCache.clear();
    },
  );

  testWidgets(
    'buildCodexReadingRoute shows Reading Portal loading veil before revealing ReaderScreen and pops directly on Back',
    (tester) async {
      final story = _sampleArtifact(
        id: 'art_portal_1',
        number: 1,
        title: 'Dracula Tome of Undying',
      ).copyWith(
        description: 'A crimson relic.',
        backdropStyle: CodexBackdropStyle.fromPreset(
          CodexBackdropPreset.crimsonCrypt,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [firebaseReadyProvider.overrideWith((ref) => false)],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: CodexButton(
                    label: 'Open Story',
                    onTap: () => Navigator.of(context).push(
                      buildCodexReadingRoute(
                        metadata: CodexReadingPortalMetadata.fromArtifact(
                          story,
                        ),
                        builder: (_) => ReaderScreen(artifact: story),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Story'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      // Dedicated Reading Portal loading veil is shown first
      expect(find.byType(ArcaneSealRing), findsOneWidget);
      expect(find.text('Dracula Tome of Undying'), findsOneWidget);
      expect(find.text('Artifact [0001]'), findsWidgets);

      // Settles cleanly into ReaderScreen
      await tester.pumpAndSettle();
      expect(find.byType(ArcaneSealRing), findsNothing);
      expect(find.text('LOG DESCRIPTION'), findsOneWidget);
      expect(find.text('‹ Archive'), findsOneWidget);

      // Pressing Back pops directly to caller without returning to the portal
      await tester.tap(find.text('‹ Archive'));
      await tester.pumpAndSettle();
      expect(find.text('Open Story'), findsOneWidget);
      expect(find.byType(ArcaneSealRing), findsNothing);
    },
  );

  testWidgets(
    'Truth Points gate Level 1 Seekers from creating logs and award unique open, read-to-end, vote, and creation points once',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final fakeFs = _FakeCouncilFirestoreService();
      final level1User = AppUser(
        uid: 'u_l1',
        displayName: 'Novice_Seeker',
        email: 'l1@codex.org',
        role: UserRole.reader,
        truthPoints: 6,
        createdAt: DateTime(2026),
      );
      expect(level1User.hierarchyLevel, 1);
      expect(level1User.canCreateLogs, isFalse);

      // 1. Level 1 Seeker is locked out of log creation in TranscribeScreen
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_tp_l1'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(level1User)),
            authorSubmissionsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.realms).overrideWith(
              (ref) => Stream.value(const []),
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value(const [])),
            authorLoreSubmissionsProvider(ArchiveDivision.entities).overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: TranscribeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('INITIATION REQUIRED · LEVEL 2'), findsOneWidget);
      expect(
        find.text('✦ 6 / 25 Truth Points (19 TP to Level 2)'),
        findsOneWidget,
      );
      expect(find.text('＋ New'), findsNothing);

      // 2. Reading a story awards completion TP only after dwell + reaching end, and voting awards once
      final art = _sampleArtifact();
      fakeFs.artifactsById[art.id] = art;

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_tp_reader'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(level1User)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: art),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Before 4s dwell AND before reaching bottom: completion TP is not awarded
      expect(fakeFs.tpByClaimKey.containsKey('complete_art_${art.id}'), isFalse);

      // Even after waiting 5s while still at top, scrollable log is not complete
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(fakeFs.tpByClaimKey.containsKey('complete_art_${art.id}'), isFalse);

      // Scrolling down to the end triggers read-to-end completion TP once
      final upvoteBtn = find.text('▲');
      await tester.ensureVisible(upvoteBtn);
      await tester.pumpAndSettle();
      expect(
        fakeFs.tpByClaimKey['complete_art_${art.id}'],
        CodexTruthPoints.storyComplete,
      );

      // Voting awards once and toggling vote never double-claims
      await tester.tap(upvoteBtn);
      await tester.pumpAndSettle();
      expect(
        fakeFs.tpByClaimKey['vote_art_${art.id}'],
        CodexTruthPoints.voteArtifact,
      );
      await tester.tap(find.text('▼'));
      await tester.pumpAndSettle();
      expect(fakeFs.totalAwardedTp, 6);

      // Re-claiming same open key returns 0
      final firstOpen = await fakeFs.awardTruthPointsOnce(
        userId: level1User.uid,
        claimKey: CodexTruthPoints.artifactOpenClaim(art.id),
        points: CodexTruthPoints.storyOpen,
      );
      final duplicateOpen = await fakeFs.awardTruthPointsOnce(
        userId: level1User.uid,
        claimKey: CodexTruthPoints.artifactOpenClaim(art.id),
        points: CodexTruthPoints.storyOpen,
      );
      expect(firstOpen, CodexTruthPoints.storyOpen);
      expect(duplicateOpen, 0);

      // 3. Level 2 Seeker (>= 25 TP) unlocks ＋ New & submitting a new log claims creation TP once
      final level2User = AppUser(
        uid: 'u_l2',
        displayName: 'Initiate_Seeker',
        email: 'l2@codex.org',
        role: UserRole.reader,
        truthPoints: 25,
        createdAt: DateTime(2026),
      );
      expect(level2User.hierarchyLevel, 2);
      expect(level2User.canCreateLogs, isTrue);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_tp_l2'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(level2User)),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value([art])),
            loreConfigProvider.overrideWith((ref) => Stream.value(const LoreConfig())),
            authorSubmissionsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.realms).overrideWith(
              (ref) => Stream.value(const []),
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value(const [])),
            authorLoreSubmissionsProvider(ArchiveDivision.entities).overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: TranscribeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('INITIATION REQUIRED · LEVEL 2'), findsNothing);
      expect(find.text('＋ New'), findsOneWidget);

      await tester.tap(find.text('＋ New'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(ArcaneSealRing), findsOneWidget);
      expect(find.text('Clairvoyance Studio'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.byType(ArcaneSealRing), findsNothing);
      expect(find.byType(StudioWizardScreen), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. The Silent Astrolabe'),
        'Ashen Lantern',
      );
      await tester.tap(find.widgetWithText(CodexChip, 'Beneficial'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('1920s London') ?? false),
        ),
        'Rome',
      );
      final descField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Briefly describe') ?? false),
      );
      await tester.ensureVisible(descField);
      await tester.pumpAndSettle();
      await tester.enterText(descField, 'Brief summary.');
      await tester.pumpAndSettle();
      final recField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Where it was found') ?? false),
      );
      await tester.ensureVisible(recField);
      await tester.pumpAndSettle();
      await tester.enterText(recField, 'Recovered safely.');
      await tester.pumpAndSettle();
      final chapField = find.descendant(
        of: find.byType(ChapterComposer),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(chapField);
      await tester.pumpAndSettle();
      await tester.enterText(chapField, 'Full first-hand account.');
      await tester.pumpAndSettle();

      final submitBtn = find.text('Submit for review');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -1000),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('Enter an artifact title.'), findsNothing);
      expect(find.text('Select an anomaly class.'), findsNothing);
      expect(
        find.text('Enter an era, time, or place of origin.'),
        findsNothing,
      );
      expect(
        find.text('Enter a short description of what is recorded in the logs.'),
        findsNothing,
      );
      expect(find.text('Enter the Adventurer recovery log.'), findsNothing);
      expect(find.text('Write the Discoverer POV chapter.'), findsNothing);
      expect(fakeFs.savedArtifactSubmissions, hasLength(1));
      expect(
        fakeFs.tpByClaimKey['create_artifacts_saved_art_1'],
        CodexTruthPoints.logCreate,
      );
      expect(find.byType(StudioWizardScreen), findsNothing);
    },
  );

  testWidgets(
    'Truth Points update live in Archive, Reader, Lore Detail, and Sanctum without refreshing',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      var currentUser = AppUser(
        uid: 'u_live_ui',
        displayName: 'Fresh_Seeker',
        email: 'fresh@codex.org',
        role: UserRole.reader,
        truthPoints: 0,
        createdAt: DateTime(2026),
      );
      final userCtrl = StreamController<AppUser?>.broadcast();
      addTearDown(userCtrl.close);

      final fakeFs = _FakeCouncilFirestoreService(
        onTruthPointsUpdated: (uid, nextTp) {
          if (uid == currentUser.uid) {
            currentUser = currentUser.copyWith(truthPoints: nextTp);
            userCtrl.add(currentUser);
          }
        },
      );
      final art = _sampleArtifact(id: 'art_live_ui');
      fakeFs.artifactsById[art.id] = art;
      final lore = LoreEntry(
        id: 'lore_live_ui',
        division: ArchiveDivision.realms,
        entryNumber: 1,
        entryCode: 'RLM-0001',
        title: 'Mirror Spire',
        classification: 'Liminal',
        originOrDomain: 'Sunken Reach',
        summary: 'Short realm log.',
        dossierContent: 'Short prose.',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );
      fakeFs.loreEntriesById[lore.id] = lore;

      // 1. ArchiveHubPage updates live from 0 TP -> 2 TP
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_live_hub'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) async* {
              yield currentUser;
              yield* userCtrl.stream;
            }),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Scaffold(
              body: ArchiveHubPage(onOpenDivision: (_) {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('✦ 0 TP'), findsOneWidget);

      await fakeFs.awardTruthPointsOnce(
        userId: currentUser.uid,
        claimKey: CodexTruthPoints.artifactOpenClaim(art.id),
        points: CodexTruthPoints.storyOpen,
      );
      await tester.pumpAndSettle();
      expect(find.text('✦ 2 TP'), findsOneWidget);

      // 2. ReaderScreen displays live TP badge and updates on completion (+4) and vote (+2)
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_live_reader'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) async* {
              yield currentUser;
              yield* userCtrl.stream;
            }),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: art),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('✦ 2 TP'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.ensureVisible(find.text('▲'));
      await tester.pumpAndSettle();
      expect(find.text('✦ 6 TP'), findsOneWidget);

      await tester.tap(find.text('▲'));
      await tester.pumpAndSettle();
      expect(find.text('✦ 8 TP'), findsOneWidget);

      // 3. LoreEntryDetailScreen displays live TP badge and updates on completion (+4)
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_live_lore'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) async* {
              yield currentUser;
              yield* userCtrl.stream;
            }),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: LoreEntryDetailScreen(entry: lore),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('✦ 8 TP'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('✦ 12 TP'), findsOneWidget);

      // 4. SanctumScreen displays the updated 12 TP immediately
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_live_sanctum'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) async* {
              yield currentUser;
              yield* userCtrl.stream;
            }),
            authorSubmissionsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.realms).overrideWith(
              (ref) => Stream.value(const []),
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value(const [])),
            authorLoreSubmissionsProvider(ArchiveDivision.entities).overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: SanctumScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('✦ 12'), findsOneWidget);
    },
  );

  testWidgets(
    'Admin can feature, reorder, and remove chapters across Artifact and Lore divisions in CouncilScreen',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      final admin = AppUser(
        uid: 'u_admin_feat',
        displayName: 'Overseer_Prime',
        email: 'admin@codex.org',
        role: UserRole.admin,
        createdAt: DateTime(2026),
      );
      final pubArt = _sampleArtifact(id: 'art_pub_feat');
      final pubEntity = LoreEntry(
        id: 'ent_pub_feat',
        division: ArchiveDivision.entities,
        entryNumber: 1,
        entryCode: 'ENT-0001',
        title: 'The Salt Scribe',
        classification: 'Elusive',
        originOrDomain: 'Glass Atrium',
        summary: 'Writes on crystalline sheets.',
        dossierContent: 'Dossier prose.',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );
      final configCtrl = StreamController<LoreConfig>.broadcast();
      addTearDown(configCtrl.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(admin)),
            loreConfigProvider.overrideWith((ref) async* {
              yield LoreConfig(featuredChapters: fakeFs.featuredChapters);
              yield* configCtrl.stream;
            }),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value([pubArt])),
            pendingArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            pendingLoreEntriesProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value(const [])),
            liveApprovedLoreEntriesProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value([pubEntity])),
            for (final d in const [
              ArchiveDivision.realms,
              ArchiveDivision.groupsOfInterest,
            ]) ...[
              pendingLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
              liveApprovedLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
            ],
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Published under Artifacts and feature the artifact
      await tester.tap(find.text('Published (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retract'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('★ Feature on Landing'));
      configCtrl.add(LoreConfig(featuredChapters: fakeFs.featuredChapters));
      await tester.pumpAndSettle();

      expect(fakeFs.featuredChapters, hasLength(1));
      expect(fakeFs.featuredChapters.single.entryId, 'art_pub_feat');

      // Switch to Entities division and feature an Entity entry too
      await tester.tap(find.text('◈ Entities'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Published (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retract'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('★ Feature on Landing'));
      configCtrl.add(LoreConfig(featuredChapters: fakeFs.featuredChapters));
      await tester.pumpAndSettle();

      expect(fakeFs.featuredChapters, hasLength(2));
      expect(fakeFs.featuredChapters[1].division, ArchiveDivision.entities);

      // Open Featured (2) tab, move second item up, and remove first
      await tester.tap(find.text('Featured (2)'));
      await tester.pumpAndSettle();
      expect(find.text('The Salt Scribe'), findsOneWidget);

      await tester.tap(find.byTooltip('Move up').at(1));
      configCtrl.add(LoreConfig(featuredChapters: fakeFs.featuredChapters));
      await tester.pumpAndSettle();
      expect(fakeFs.featuredChapters.first.entryId, 'ent_pub_feat');

      await tester.tap(find.text('Remove from Featured').first);
      configCtrl.add(LoreConfig(featuredChapters: fakeFs.featuredChapters));
      await tester.pumpAndSettle();
      expect(fakeFs.featuredChapters, hasLength(1));
      expect(fakeFs.featuredChapters.single.entryId, 'art_pub_feat');
    },
  );

  testWidgets(
    'Council Members tab enforces Level 4 cap for Admin and Level 5 / Overseer promotion for Super Admin without displaying Puppeteer',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      final admin = AppUser(
        uid: 'u_admin_mgr',
        displayName: 'Overseer_A',
        email: 'admin@codex.org',
        role: UserRole.admin,
        createdAt: DateTime(2026),
      );
      final superAdmin = AppUser(
        uid: 'u_super_mgr',
        displayName: 'Hidden_Zero',
        email: 'super@codex.org',
        role: UserRole.superAdmin,
        inUniverseRole: 'The Puppeteer',
        createdAt: DateTime(2026),
      );
      final member = AppUser(
        uid: 'u_seeker_cap',
        displayName: 'Chronicler_Vex',
        email: 'vex@codex.org',
        role: UserRole.reader,
        truthPoints: 400,
        createdAt: DateTime(2026),
      );

      // 1. Regular Admin sees Level 4 assignment, NOT Level 5 or Admin/Overseer
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_admin_members'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(admin)),
            allUsersProvider.overrideWith((ref) => Stream.value([admin, member])),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            pendingArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            for (final d in const [
              ArchiveDivision.realms,
              ArchiveDivision.groupsOfInterest,
              ArchiveDivision.entities,
            ]) ...[
              pendingLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
              liveApprovedLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
            ],
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();

      expect(find.text('Chronicler_Vex'), findsOneWidget);
      expect(find.text('The Scholar · Level 3 · ✦ 400 TP'), findsOneWidget);
      expect(find.text('Assign Level 4'), findsOneWidget);
      expect(find.text('Assign Level 5'), findsNothing);
      expect(find.text('Admin · The Overseer'), findsNothing);
      expect(find.textContaining('Puppeteer'), findsNothing);

      await tester.tap(find.text('Assign Level 4'));
      await tester.pumpAndSettle();
      expect(fakeFs.hierarchyUpdates.last.assignedLevel, 4);

      // 2. Super Admin unlocks Level 5 + Admin · The Overseer while Puppeteer stays hidden
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_super_members'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(superAdmin)),
            allUsersProvider.overrideWith(
              (ref) => Stream.value([superAdmin, member]),
            ),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            pendingArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            for (final d in const [
              ArchiveDivision.realms,
              ArchiveDivision.groupsOfInterest,
              ArchiveDivision.entities,
            ]) ...[
              pendingLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
              liveApprovedLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
            ],
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Puppeteer'), findsNothing);
      expect(find.text('Assign Level 5'), findsOneWidget);
      expect(find.text('Admin · The Overseer'), findsOneWidget);

      await tester.tap(find.text('Admin · The Overseer'));
      await tester.pumpAndSettle();
      expect(fakeFs.hierarchyUpdates.last.role, UserRole.admin);

      await tester.ensureVisible(find.text('Assign Level 5'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Assign Level 5'));
      await tester.pumpAndSettle();
      expect(fakeFs.hierarchyUpdates.last.assignedLevel, 5);
    },
  );

  testWidgets(
    'Council Members tab supports searching by name, email, rank title, and level without matching secret title',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      final superAdmin = AppUser(
        uid: 'u_super_search',
        displayName: 'ThirdTempest',
        email: 'zero@codex.org',
        role: UserRole.superAdmin,
        inUniverseRole: 'The Puppeteer',
        createdAt: DateTime(2026),
      );
      final alucard = AppUser(
        uid: 'u_alucard',
        displayName: 'Alucard, Son of Dracula',
        email: 'alucard@codex.org',
        role: UserRole.moderator,
        createdAt: DateTime(2026),
      );
      final initiate = AppUser(
        uid: 'u_initiate',
        displayName: 'TestTwo',
        email: 'test2@codex.org',
        role: UserRole.reader,
        truthPoints: 4,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(superAdmin)),
            allUsersProvider.overrideWith(
              (ref) => Stream.value([alucard, initiate, superAdmin]),
            ),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            pendingArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            for (final d in const [
              ArchiveDivision.realms,
              ArchiveDivision.groupsOfInterest,
              ArchiveDivision.entities,
            ]) ...[
              pendingLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
              liveApprovedLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
            ],
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Members'));
      await tester.pumpAndSettle();

      final searchField = find.byType(TextField);
      expect(searchField, findsOneWidget);
      expect(find.text('Alucard, Son of Dracula'), findsOneWidget);
      expect(find.text('TestTwo'), findsOneWidget);

      await tester.enterText(searchField, 'Alucard');
      await tester.pumpAndSettle();
      expect(find.text('Alucard, Son of Dracula'), findsOneWidget);
      expect(find.text('TestTwo'), findsNothing);

      // Searching by level or email also resolves the member
      await tester.enterText(searchField, 'level 1');
      await tester.pumpAndSettle();
      expect(find.text('TestTwo'), findsOneWidget);
      expect(find.text('Alucard, Son of Dracula'), findsNothing);

      // Secret Super Admin title must not match via search
      await tester.enterText(searchField, 'Puppeteer');
      await tester.pumpAndSettle();
      expect(find.text('No matching members found.'), findsOneWidget);
      expect(find.text('ThirdTempest'), findsNothing);

      // Clear restores all members
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('Alucard, Son of Dracula'), findsOneWidget);
      expect(find.text('TestTwo'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('ThirdTempest'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('ThirdTempest'), findsOneWidget);
    },
  );

  testWidgets(
    'Sanctum no longer renders branch selectors and displays pending or assigned Level 2/3 titles',
    (tester) async {
      final lv2Pending = AppUser(
        uid: 'u_lv2_pending',
        displayName: 'Field_Scout',
        email: 'lv2@codex.org',
        role: UserRole.reader,
        truthPoints: 30,
        createdAt: DateTime(2026),
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_lv2_pending_sanctum'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(lv2Pending)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: SanctumScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The Vanguard · Level 2'), findsOneWidget);
      expect(find.text('LEVEL 2 VANGUARD BRANCH'), findsNothing);
      expect(find.widgetWithText(CodexChip, 'The Adventurer'), findsNothing);

      final lv3User = AppUser(
        uid: 'u_lv3_branch',
        displayName: 'Archivist_Scribe',
        email: 'lv3@codex.org',
        role: UserRole.author,
        authorBranch: 'The Sage',
        createdAt: DateTime(2026),
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_lv3_branches'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(lv3User)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: SanctumScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('The Sage · Level 3'), findsOneWidget);
      expect(find.text('LEVEL 3 ORDER BRANCH'), findsNothing);
      expect(find.widgetWithText(CodexChip, 'The Seer'), findsNothing);
    },
  );

  testWidgets(
    'ChapterComposer Preview preserves leading spaces and leading blank lines',
    (tester) async {
      final flushCtrl = CodexMarkupEditingController(
        text: '[fx=whisper,bold]help[/fx]',
      );
      final indentedCtrl = CodexMarkupEditingController(
        text: '\n\n                    [fx=whisper,bold]help[/fx]',
      );
      addTearDown(flushCtrl.dispose);
      addTearDown(indentedCtrl.dispose);

      // Pump flush control vs indented control in Preview
      await tester.pumpWidget(
        MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: Scaffold(body: ChapterComposer(controller: flushCtrl)),
        ),
      );
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      final flushRich = tester.widget<RichText>(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().contains('help'),
        ),
      );
      final flushOrigin = tester.getTopLeft(find.byWidget(flushRich));

      await tester.pumpWidget(
        MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: Scaffold(body: ChapterComposer(controller: indentedCtrl)),
        ),
      );
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      final indentedRich = tester.widget<RichText>(
        find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().contains('help'),
        ),
      );
      final indentedTopLeft = tester.getTopLeft(find.byWidget(indentedRich));

      // Leading blank lines shift the text block downward
      expect(indentedTopLeft.dy, greaterThan(flushOrigin.dy + 30));
      // Leading horizontal spaces remain intact inside the rendered span
      expect(indentedRich.text.toPlainText(), contains('\u00A0' * 20));
    },
  );

  testWidgets(
    'Council Pending, Published, and Featured tabs support live search and direct star featuring on Published logs',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      final admin = AppUser(
        uid: 'u_admin_search_star',
        displayName: 'Overseer_Search',
        email: 'overseer@codex.org',
        role: UserRole.admin,
        createdAt: DateTime(2026),
      );
      final pend1 = _sampleArtifact(
        id: 'art_pend_1',
        number: 0,
        title: 'Whispering Compass',
        origin: 'Alexandria',
      ).copyWith(status: ArtifactStatus.pending);
      final pend2 = _sampleArtifact(
        id: 'art_pend_2',
        number: 0,
        title: 'Ashen Sundial',
        origin: 'Thebes',
      ).copyWith(status: ArtifactStatus.pending);
      final pub1 = _sampleArtifact(
        id: 'art_pub_1',
        number: 101,
        title: 'Brass Astrolabe',
        origin: 'Memphis',
      );
      final pub2 = _sampleArtifact(
        id: 'art_pub_2',
        number: 202,
        title: 'Obsidian Bell',
        origin: 'Babylon',
      );
      final configCtrl = StreamController<LoreConfig>.broadcast();
      addTearDown(configCtrl.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(admin)),
            loreConfigProvider.overrideWith((ref) async* {
              yield LoreConfig(featuredChapters: fakeFs.featuredChapters);
              yield* configCtrl.stream;
            }),
            pendingArtifactsProvider.overrideWith(
              (ref) => Stream.value([pend1, pend2]),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([pub1, pub2]),
            ),
            for (final d in const [
              ArchiveDivision.realms,
              ArchiveDivision.groupsOfInterest,
              ArchiveDivision.entities,
            ]) ...[
              pendingLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
              liveApprovedLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
            ],
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Search Pending tab
      expect(find.text('Whispering Compass'), findsOneWidget);
      expect(find.text('Ashen Sundial'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Thebes');
      await tester.pumpAndSettle();
      expect(find.text('Ashen Sundial'), findsOneWidget);
      expect(find.text('Whispering Compass'), findsNothing);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 2. Switch to Published, search, and feature directly via the star icon button
      await tester.tap(find.text('Published (2)'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.star_border_rounded), findsNWidgets(2));

      await tester.enterText(find.byType(TextField), '0202');
      await tester.pumpAndSettle();
      expect(find.text('Obsidian Bell'), findsOneWidget);
      expect(find.text('Brass Astrolabe'), findsNothing);

      // Tap the star button directly on the Published row (without clicking Retract)
      await tester.tap(find.byIcon(Icons.star_border_rounded).first);
      configCtrl.add(LoreConfig(featuredChapters: fakeFs.featuredChapters));
      await tester.pumpAndSettle();
      expect(fakeFs.featuredChapters, hasLength(1));
      expect(fakeFs.featuredChapters.single.entryId, 'art_pub_2');
      expect(find.byIcon(Icons.star_rounded), findsOneWidget);

      // Clear search and feature Brass Astrolabe via its star too
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.star_border_rounded).first);
      configCtrl.add(LoreConfig(featuredChapters: fakeFs.featuredChapters));
      await tester.pumpAndSettle();
      expect(fakeFs.featuredChapters, hasLength(2));

      // 3. Switch to Featured (2) and verify live search
      await tester.tap(find.text('Featured (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Obsidian Bell'), findsOneWidget);
      expect(find.text('Brass Astrolabe'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Memphis');
      await tester.pumpAndSettle();
      expect(find.text('Brass Astrolabe'), findsOneWidget);
      expect(find.text('Obsidian Bell'), findsNothing);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('Obsidian Bell'), findsOneWidget);
    },
  );

  testWidgets(
    'showRelicCropDialog crops to 1:1 within storage cap and ReaderScreen renders un-cropped CodexIllustrationFrame',
    (tester) async {
      final rec = ui.PictureRecorder();
      final canvas = Canvas(rec);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 800, 400),
        Paint()..color = const Color(0xFF443322),
      );
      final pic = rec.endRecording();
      final syncImg = pic.toImageSync(800, 400);
      pic.dispose();
      addTearDown(syncImg.dispose);

      // Valid 1x1 PNG bytes for staged Image.memory verification
      final validPngBytes = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      );

      PreparedCodexImage? croppedResult;
      await tester.pumpWidget(
        MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    croppedResult = await showRelicCropDialog(
                      ctx,
                      rawBytes: validPngBytes,
                      preDecodedImage: syncImg,
                      prepareImage: (raw, {normalizedCropRect}) async {
                        final r = CodexImageProcessor.computeCropRect(
                          const Size(800, 400),
                          normalizedCropRect ?? const Rect.fromLTWH(0, 0, 1, 1),
                        );
                        return PreparedCodexImage(
                          bytes: raw,
                          width: r.width.round(),
                          height: r.height.round(),
                          extension: 'png',
                        );
                      },
                    );
                  },
                  child: const Text('Open Cropper'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Cropper'));
      await tester.pumpAndSettle();

      expect(find.text('Crop & Resize Relic Illustration'), findsOneWidget);
      expect(find.byType(RawImage), findsOneWidget);
      await tester.tap(find.text('1:1'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apply & Save'));
      await tester.pumpAndSettle();

      expect(croppedResult, isNotNull);
      expect(croppedResult!.width, croppedResult!.height);
      expect(
        croppedResult!.byteLength,
        lessThanOrEqualTo(CodexImageProcessor.maxStoredBytes),
      );

      // Verify ReaderScreen displays staged image inside CodexIllustrationFrame with BoxFit.contain
      final artWithImg = _sampleArtifact(
        id: 'art_img_frame',
        number: 3,
      ).copyWith(stagedImageBase64: base64Encode(croppedResult!.bytes));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: artWithImg),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CodexIllustrationFrame), findsOneWidget);
      final renderedImg = tester.widget<Image>(find.byType(Image).first);
      expect(renderedImg.fit, BoxFit.contain);
      expect(find.text('Inspect'), findsOneWidget);
    },
  );

  testWidgets(
    'Root navigation rail shows About Us below Sanctum and opens AboutUsScreen',
    (tester) async {
      final seeker = AppUser(
        uid: 'u_nav_about',
        displayName: 'Nav_Tester',
        email: 'nav@codex.org',
        role: UserRole.reader,
        createdAt: DateTime(2026),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(seeker)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            for (final d in const [
              ArchiveDivision.realms,
              ArchiveDivision.groupsOfInterest,
              ArchiveDivision.entities,
            ])
              liveApprovedLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      final sanctumPos = tester.getTopLeft(find.text('Sanctum'));
      final aboutPos = tester.getTopLeft(find.text('About Us'));
      expect(aboutPos.dy, greaterThan(sanctumPos.dy));

      await tester.tap(find.text('About Us'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutUsScreen), findsOneWidget);
      expect(find.text('DASHBOARD  /  ABOUT US'), findsOneWidget);
      expect(find.text('Hierarchy Role'), findsOneWidget);
    },
  );

  testWidgets(
    'AboutUsScreen renders all 10 tarot roles at 360px and opens zoomed role detail page on tap',
    (tester) async {
      tester.view.physicalSize = const Size(360, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: AboutUsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('THE LIVING ARCHIVE'), findsOneWidget);
      expect(find.text('01  /  Our history'), findsOneWidget);
      expect(find.text('About the Codex Catalogue'), findsOneWidget);
      expect(find.text('Our Origin & Mandate'), findsOneWidget);
      expect(find.text('What We Discover & Gather'), findsOneWidget);
      expect(find.text('Secrecy & Vigilance'), findsOneWidget);
      expect(find.text('Our goal'), findsOneWidget);
      expect(find.text('02  /  Category'), findsOneWidget);
      expect(find.text('Hierarchy Role'), findsOneWidget);
      expect(find.text('LEVEL 1'), findsOneWidget);
      expect(find.text('LEVEL 2'), findsOneWidget);
      expect(find.text('LEVEL 3'), findsOneWidget);
      expect(find.text('LEVEL 4'), findsOneWidget);
      expect(find.text('LEVEL 5'), findsOneWidget);
      expect(find.text('BEYOND THE KNOWN'), findsOneWidget);

      for (final title in const [
        'Seeker',
        'Adventurer',
        'Enforcer',
        'Architect',
        'Observer',
        'Seer',
        'Sage',
        'Inquisitor',
        'Overseer',
        '???',
      ]) {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.text('Archetic'), findsNothing);
      expect(find.text('The archive remembers.'), findsOneWidget);

      // Tap Architect tarot card and verify Hero zoom transition to AboutRoleDetailScreen
      final architectCard = find.widgetWithText(AboutTarotCard, 'Architect');
      await tester.ensureVisible(architectCard);
      await tester.pumpAndSettle();
      await tester.tap(architectCard);
      await tester.pumpAndSettle();

      expect(find.byType(AboutRoleDetailScreen), findsOneWidget);
      expect(find.text('LEVEL 2 · THE VANGUARD'), findsOneWidget);
      expect(find.text('Archival Calling'), findsOneWidget);
      expect(find.text('Duties & Privileges'), findsOneWidget);
      final zoomed = tester.widget<AboutTarotIllustration>(
        find.byType(AboutTarotIllustration),
      );
      expect(zoomed.size, 240);

      await tester.tap(find.text('‹ About Us'));
      await tester.pumpAndSettle();
      expect(find.byType(AboutRoleDetailScreen), findsNothing);
      expect(find.byType(AboutUsScreen), findsOneWidget);
    },
  );

  testWidgets(
    'Level 2 user sees About Us notification badge, confirms permanent calling once, and indicates assigned role',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      final pendingLv2 = AppUser(
        uid: 'u_lv2_choose',
        displayName: 'Vanguard_Trial',
        email: 'vanguard@codex.org',
        role: UserRole.reader,
        truthPoints: 30,
        createdAt: DateTime(2026),
      );
      final testUserProvider = StateProvider<AppUser?>((ref) => pendingLv2);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(ref.watch(testUserProvider)),
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            for (final d in const [
              ArchiveDivision.realms,
              ArchiveDivision.groupsOfInterest,
              ArchiveDivision.entities,
            ])
              liveApprovedLoreEntriesProvider(d)
                  .overrideWith((ref) => Stream.value(const [])),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      // About Us nav item shows pending badge '1'
      expect(find.text('About Us'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);

      await tester.tap(find.text('About Us'));
      await tester.pumpAndSettle();

      expect(find.text('CALLING AWAITS · LEVEL 2 THE VANGUARD'), findsOneWidget);
      expect(
        find.text('Current standing: The Vanguard (Unassigned)'),
        findsOneWidget,
      );
      expect(find.text('CHOOSE ONE BELOW'), findsOneWidget);
      expect(find.text('CHOOSE'), findsNWidgets(4));
      expect(find.text('ASSIGNED'), findsNothing);

      // Open Architect detail and choose permanent calling with confirmation
      final architectCard = find.widgetWithText(AboutTarotCard, 'Architect');
      await tester.ensureVisible(architectCard);
      await tester.pumpAndSettle();
      await tester.tap(architectCard);
      await tester.pumpAndSettle();

      expect(find.text('Choose Architect as Calling'), findsOneWidget);
      await tester.ensureVisible(find.text('Choose Architect as Calling'));
      await tester.tap(find.text('Choose Architect as Calling'));
      await tester.pumpAndSettle();

      expect(find.text('Seal Calling: The Architect?'), findsOneWidget);
      await tester.tap(find.text('Confirm Calling'));
      await tester.pumpAndSettle();

      expect(fakeFs.sealedBranches, [(uid: 'u_lv2_choose', branch: 'The Architect')]);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AboutRoleDetailScreen)),
      );
      container.read(testUserProvider.notifier).state = pendingLv2.copyWith(
        vanguardBranch: 'The Architect',
      );
      await tester.pumpAndSettle();

      // Detail screen now shows locked/assigned state and no choose button
      expect(find.text('CURRENTLY ASSIGNED'), findsOneWidget);
      expect(find.text('CALLING SEALED'), findsOneWidget);
      expect(find.text('Choose Architect as Calling'), findsNothing);

      await tester.ensureVisible(find.text('‹ About Us'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('‹ About Us'));
      await tester.pumpAndSettle();

      // Nav badge cleared, ASSIGNED shown on Architect card, sibling card locked
      expect(find.text('1'), findsNothing);
      expect(find.text('ASSIGNED'), findsOneWidget);
      expect(find.text('The Architect · Level 2'), findsOneWidget);

      final enforcerCard = find.widgetWithText(AboutTarotCard, 'Enforcer');
      await tester.ensureVisible(enforcerCard);
      await tester.pumpAndSettle();
      await tester.tap(enforcerCard);
      await tester.pumpAndSettle();

      expect(find.text('CALLING LOCKED'), findsOneWidget);
      expect(find.text('Choose Enforcer as Calling'), findsNothing);
    },
  );

  testWidgets(
    'Level 3 user sees Scholar calling notification and ASSIGNED indicator once Sage is sealed',
    (tester) async {
      final pendingLv3 = AppUser(
        uid: 'u_lv3_choose',
        displayName: 'Scholar_Trial',
        email: 'scholar@codex.org',
        role: UserRole.reader,
        truthPoints: 110,
        vanguardBranch: 'The Architect',
        createdAt: DateTime(2026),
      );
      final testUserProvider = StateProvider<AppUser?>((ref) => pendingLv3);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(ref.watch(testUserProvider)),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: AboutUsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CALLING AWAITS · LEVEL 3 THE SCHOLAR'), findsOneWidget);
      expect(
        find.text('Current standing: The Scholar (Unassigned)'),
        findsOneWidget,
      );
      expect(find.text('CHOOSE'), findsNWidgets(2));
      expect(find.text('ASSIGNED'), findsNothing);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AboutUsScreen)),
      );
      container.read(testUserProvider.notifier).state = pendingLv3.copyWith(
        authorBranch: 'The Sage',
      );
      await tester.pumpAndSettle();

      expect(find.text('CALLING AWAITS · LEVEL 3 THE SCHOLAR'), findsNothing);
      expect(find.text('ASSIGNED'), findsOneWidget);
      expect(find.text('The Sage · Level 3'), findsOneWidget);
    },
  );

  testWidgets(
    'Assigned Keepers list renders inside role detail cards and ARCANA X renders the glitching Throne entry',
    (tester) async {
      final currentAdmin = AppUser(
        uid: 'u_overseer_me',
        displayName: 'ThirdTempest',
        email: 'admin@codex.org',
        role: UserRole.admin,
        truthPoints: 320,
        createdAt: DateTime(2026),
      );
      final roster = [
        HierarchyRosterEntry(
          uid: 'u_overseer_me',
          displayName: 'ThirdTempest',
          rankTitle: 'The Overseer',
          assignedRoleId: 'overseer',
          hierarchyLevel: 5,
          truthPoints: 320,
        ),
        HierarchyRosterEntry(
          uid: 'u_overseer_2',
          displayName: 'Vespera',
          rankTitle: 'The Overseer',
          assignedRoleId: 'overseer',
          hierarchyLevel: 5,
          truthPoints: 410,
        ),
        HierarchyRosterEntry(
          uid: 'u_arch_1',
          displayName: 'Solon',
          rankTitle: 'The Architect',
          assignedRoleId: 'architect',
          hierarchyLevel: 2,
          truthPoints: 45,
        ),
      ];

      final overseerRole = kAboutHierarchyTiers
          .expand((t) => t.roles)
          .firstWhere((r) => r.id == 'overseer');
      final mysteryRole = kAboutHierarchyTiers
          .expand((t) => t.roles)
          .firstWhere((r) => r.isMystery);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_assigned_overseer'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(currentAdmin),
            ),
            allUsersProvider.overrideWith((ref) => Stream.value(const [])),
            hierarchyRosterProvider.overrideWith((ref) => Stream.value(roster)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: AboutRoleDetailScreen(role: overseerRole),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Assigned Keepers'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Vespera'), findsOneWidget);
      expect(find.text('ThirdTempest'), findsOneWidget);
      expect(find.text('YOU'), findsOneWidget);
      expect(find.text('✦ 410 TP'), findsOneWidget);
      expect(find.text('✦ 320 TP'), findsOneWidget);
      expect(find.text('Solon'), findsNothing);

      // ARCANA X (???) renders 1 glitching Throne entry cleanly at mobile width without orphan dots
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_assigned_mystery'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(currentAdmin),
            ),
            allUsersProvider.overrideWith((ref) => Stream.value(const [])),
            hierarchyRosterProvider.overrideWith((ref) => Stream.value(roster)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: AboutRoleDetailScreen(role: mysteryRole),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1'), findsOneWidget);
      expect(find.textContaining('[DATA EXPUNGED]'), findsAtLeastNWidgets(2));
      expect(find.textContaining('[DATA CORRUPTED'), findsAtLeastNWidgets(2));
      expect(find.text('THE THRONE'), findsOneWidget);
      expect(find.text('ASSIGNED KEEPERS'), findsOneWidget);
      expect(find.text('Vespera'), findsNothing);
      expect(find.text('ThirdTempest'), findsNothing);
      tester.view.reset();

      // Admin also sees other Level 5 users from allUsersProvider even if hierarchy_roster fails
      final promotedFromCouncil = AppUser(
        uid: 'u_alucard',
        displayName: 'Alucard, Son of Dracula',
        email: 'alucard@codex.org',
        role: UserRole.admin,
        assignedLevel: 5,
        truthPoints: 18,
        createdAt: DateTime(2026),
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_assigned_admin_fallback'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith(
              (ref) => _FakeCouncilFirestoreService(),
            ),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(currentAdmin),
            ),
            allUsersProvider.overrideWith(
              (ref) => Stream.value([currentAdmin, promotedFromCouncil]),
            ),
            hierarchyRosterProvider.overrideWith(
              (ref) => Stream.error(StateError('permission-denied')),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: AboutRoleDetailScreen(role: overseerRole),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Alucard, Son of Dracula'), findsOneWidget);
      expect(find.text('ThirdTempest'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    },
  );

  testWidgets(
    'Photosensitive warning gate appears before exploring Landing or Dashboard and toggles Safe Motion across the app',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_photosensitive_gate'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
            photosensitiveWarningAcknowledgedProvider.overrideWith(
              (ref) => false,
            ),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Warning gate blocks Landing & Dashboard until acknowledged
      expect(find.text('PHOTOSENSITIVE & MOTION NOTICE'), findsOneWidget);
      expect(find.text('Visual Effects Warning'), findsOneWidget);
      expect(find.text('Performance Mode (Reduce Lag)'), findsOneWidget);
      expect(find.byType(LandingScreen), findsNothing);
      expect(find.text('GRAND ARCHIVE'), findsNothing);

      // Enable Safe Motion & Continue
      await tester.ensureVisible(find.text('Enable Safe Motion & Continue'));
      await tester.tap(find.text('Enable Safe Motion & Continue'));
      await tester.pumpAndSettle();

      expect(find.byType(LandingScreen), findsOneWidget);
      expect(find.text('Safe Motion: ON'), findsOneWidget);
      expect(find.text('Perf Mode: OFF'), findsOneWidget);
      final landingElement = tester.element(find.byType(LandingScreen));
      expect(CodexRenderModeScope.isSafeMode(landingElement), isTrue);
      expect(CodexRenderModeScope.isPerformanceMode(landingElement), isFalse);
      // Safe Mode alone keeps Landing mist/runes active while Performance Mode disables them
      expect(find.byType(EtherealMistOverlay), findsNWidgets(2));

      // Enter Dashboard and verify Settings reflects Safe Mode ON & Performance Mode OFF
      await tester.ensureVisible(find.text('Browse the Grand Archive'));
      await tester.tap(find.text('Browse the Grand Archive'));
      await tester.pumpAndSettle();
      expect(find.text('GRAND ARCHIVE'), findsOneWidget);

      await tester.tap(find.text('Sanctum'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      expect(find.text('Photosensitive Safe Mode'), findsOneWidget);
      expect(find.text('Performance Mode'), findsOneWidget);
      final safeSwitch = find.byType(Switch).at(0);
      final perfSwitch = find.byType(Switch).at(1);
      await tester.ensureVisible(safeSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(safeSwitch).value, isTrue);
      expect(tester.widget<Switch>(perfSwitch).value, isFalse);

      await tester.tap(safeSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(safeSwitch).value, isFalse);
      final settingsEl1 = tester.element(find.byType(SanctumSettingsScreen));
      expect(CodexRenderModeScope.isSafeMode(settingsEl1), isFalse);
      expect(CodexRenderModeScope.isPerformanceMode(settingsEl1), isFalse);

      await tester.ensureVisible(perfSwitch);
      await tester.pumpAndSettle();
      await tester.tap(perfSwitch);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(perfSwitch).value, isTrue);
      final settingsEl2 = tester.element(find.byType(SanctumSettingsScreen));
      expect(CodexRenderModeScope.isSafeMode(settingsEl2), isFalse);
      expect(CodexRenderModeScope.isPerformanceMode(settingsEl2), isTrue);
    },
  );

  testWidgets(
    'StudioWizardScreen supports fullscreen editing for Description, ChapterComposer, Lore Summary/Dossier, and Memorandums',
    (tester) async {
      final seeker = AppUser(
        uid: 'u_fs',
        displayName: 'Long_Scribe',
        email: 'fs@codex.org',
        role: UserRole.author,
        truthPoints: 120,
        createdAt: DateTime(2026),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(seeker)),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            loreConfigProvider.overrideWith((ref) => Stream.value(const LoreConfig())),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Description fullscreen, type long text, verify word/char count & persistence
      final descExpand = find.byTooltip('Open Description fullscreen');
      await tester.ensureVisible(descExpand);
      await tester.pumpAndSettle();
      await tester.tap(descExpand);
      await tester.pumpAndSettle();

      expect(find.byType(CodexFullscreenEditorScreen), findsOneWidget);
      expect(find.text('DESCRIPTION'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(CodexFullscreenEditorScreen),
          matching: find.byType(TextField),
        ),
        'A very long chronicle description that needed more vertical room.',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('10 words'), findsOneWidget);

      await tester.tap(find.text('⤡ Done'));
      await tester.pumpAndSettle();
      expect(find.byType(CodexFullscreenEditorScreen), findsNothing);
      expect(
        find.text(
          'A very long chronicle description that needed more vertical room.',
        ),
        findsOneWidget,
      );

      // 2. Open Discoverer POV chapter fullscreen & edit
      final chapterExpand = find.text('⤢ Fullscreen');
      await tester.ensureVisible(chapterExpand);
      await tester.pumpAndSettle();
      await tester.tap(chapterExpand);
      await tester.pumpAndSettle();

      expect(find.byType(CodexFullscreenEditorScreen), findsOneWidget);
      expect(find.text('DISCOVERER POV CHAPTER'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(CodexFullscreenEditorScreen),
          matching: find.byType(TextField),
        ),
        'The lantern flickered in the deep vault.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('⤡ Done'));
      await tester.pumpAndSettle();
      expect(
        find.text('The lantern flickered in the deep vault.'),
        findsOneWidget,
      );

      // 3. Add Memorandum and open it fullscreen
      final addMemo = find.text('＋ Add Memorandum');
      await tester.ensureVisible(addMemo);
      await tester.pumpAndSettle();
      await tester.tap(addMemo);
      await tester.pumpAndSettle();

      final memoExpand = find.byTooltip('Open memorandum 1 fullscreen');
      await tester.ensureVisible(memoExpand);
      await tester.pumpAndSettle();
      await tester.tap(memoExpand);
      await tester.pumpAndSettle();

      expect(find.text('MEMORANDUM 01'), findsWidgets);
      await tester.enterText(
        find.descendant(
          of: find.byType(CodexFullscreenEditorScreen),
          matching: find.byType(TextField),
        ),
        'Sages addendum recorded at dusk.',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('⤡ Done'));
      await tester.pumpAndSettle();
      expect(find.text('Sages addendum recorded at dusk.'), findsOneWidget);

      // 4. Switch to Realm division and verify Lore Summary fullscreen works
      final realmChip = find.text('❖ Realm');
      await tester.ensureVisible(realmChip);
      await tester.pumpAndSettle();
      await tester.tap(realmChip);
      await tester.pumpAndSettle();

      final loreSummaryExpand = find.byTooltip('Open Summary fullscreen');
      await tester.ensureVisible(loreSummaryExpand);
      await tester.pumpAndSettle();
      await tester.tap(loreSummaryExpand);
      await tester.pumpAndSettle();
      expect(find.text('SUMMARY'), findsOneWidget);
      await tester.tap(find.text('⤡ Done'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'ChapterComposer Format studio auto-fills highlighted words and applies Font, Size, Color, and Effects at once',
    (tester) async {
      final ctrl = CodexMarkupEditingController(
        text: 'The crimson lantern burned bright.',
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: CodexTheme.build(CodexThemeMode.dark),
          home: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: ChapterComposer(controller: ctrl),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Highlight "crimson lantern" in the editor
      ctrl.selection = const TextSelection(baseOffset: 4, extentOffset: 19);
      await tester.pumpAndSettle();

      expect(find.text('✦ Format "crimson lantern"'), findsOneWidget);
      await tester.tap(find.text('✦ Format "crimson lantern"'));
      await tester.pumpAndSettle();

      expect(find.text('FORMAT SELECTION'), findsOneWidget);
      // Highlighted words are automatically filled in Target Words field
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('crimson lantern'),
        ),
        findsWidgets,
      );

      // Choose Font, Size, Color, and two Effects all at once
      for (final label in const [
        'Cinzel',
        'Large',
        'Crimson',
        'Bold Ink',
        'Arcane Glow',
      ]) {
        final chip = find.widgetWithText(CodexChip, label);
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
      }

      final applyBtn = find.text('Apply Styles');
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      expect(
        ctrl.text,
        'The [font=cinzel][size=lg][color=#D0604A][fx=bold,glow]crimson lantern[/fx][/color][/size][/font] burned bright.',
      );
      expect(ctrl.selection.textInside(ctrl.text), 'crimson lantern');
    },
  );

  testWidgets(
    'Save draft persists Artifact & Lore drafts to Firestore, shows them under Draft filter, promotes on submit with TP, and supports Delete',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final fakeFs = _FakeCouncilFirestoreService();
      final author = AppUser(
        uid: 'u_draft',
        displayName: 'Draft_Scribe',
        email: 'draft@codex.org',
        role: UserRole.reader,
        truthPoints: 30,
        createdAt: DateTime(2026),
      );
      final authorSubsCtrl = StreamController<List<Artifact>>.broadcast();
      final realmSubsCtrl = StreamController<List<LoreEntry>>.broadcast();
      addTearDown(() async {
        await authorSubsCtrl.close();
        await realmSubsCtrl.close();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(author)),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            loreConfigProvider.overrideWith((ref) => Stream.value(const LoreConfig())),
            authorSubmissionsProvider.overrideWith((ref) async* {
              yield const [];
              yield* authorSubsCtrl.stream;
            }),
            authorLoreSubmissionsProvider(ArchiveDivision.realms).overrideWith(
              (ref) async* {
                yield const [];
                yield* realmSubsCtrl.stream;
              },
            ),
            authorLoreSubmissionsProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value(const [])),
            authorLoreSubmissionsProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: TranscribeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Open Studio and save an Artifact draft (partially filled)
      await tester.tap(find.text('＋ New'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. The Silent Astrolabe'),
        'Unfinished Astrolabe',
      );
      await tester.pumpAndSettle();

      final saveDraftBtn = find.text('Save draft');
      await tester.ensureVisible(saveDraftBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveDraftBtn);
      await tester.pumpAndSettle();

      expect(find.byType(StudioWizardScreen), findsNothing);
      expect(fakeFs.savedArtifactSubmissions, hasLength(1));
      expect(
        fakeFs.savedArtifactSubmissions.single.status,
        ArtifactStatus.draft,
      );
      expect(fakeFs.savedArtifactSubmissions.single.title, 'Unfinished Astrolabe');

      // Emit the saved draft into the live author stream and filter by Draft
      final savedDraft = fakeFs.savedArtifactSubmissions.single.copyWith(
        id: 'saved_art_1',
      );
      authorSubsCtrl.add([savedDraft]);
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(CodexChip, 'Draft'));
      await tester.pumpAndSettle();
      expect(find.text('Unfinished Astrolabe'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      // Delete draft removes it
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(fakeFs.deletedIds, ['saved_art_1']);

      // 2. Save a Realm draft and later submit it for review -> promotes to PENDING & awards +5 TP
      authorSubsCtrl.add(const []);
      await tester.tap(find.text('＋ New'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('❖ Realm'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter realm name...'),
        'Veiled Horizon',
      );
      await tester.pumpAndSettle();

      final realmSaveDraft = find.text('Save draft');
      await tester.ensureVisible(realmSaveDraft);
      await tester.pumpAndSettle();
      await tester.tap(realmSaveDraft);
      await tester.pumpAndSettle();

      expect(fakeFs.savedLoreSubmissions, hasLength(1));
      expect(fakeFs.savedLoreSubmissions.single.status, ArtifactStatus.draft);
      expect(fakeFs.totalAwardedTp, 0);

      final savedRealmDraft = fakeFs.savedLoreSubmissions.single.copyWith(
        id: 'saved_lore_1',
      );
      realmSubsCtrl.add([savedRealmDraft]);
      await tester.pumpAndSettle();
      expect(find.text('Veiled Horizon'), findsOneWidget);

      // Re-open the draft, complete required fields, and submit for review
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CodexChip, 'Stable'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter planar coordinate...'),
        'Outer Veil',
      );
      final summaryField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Concise summary') ?? false),
      );
      await tester.ensureVisible(summaryField);
      await tester.pumpAndSettle();
      await tester.enterText(summaryField, 'Realm summary.');
      final dossierField = find.descendant(
        of: find.byType(ChapterComposer),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(dossierField);
      await tester.pumpAndSettle();
      await tester.enterText(dossierField, 'Full realm dossier.');
      final submitBtn = find.text('Submit for review');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -1000),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeFs.savedLoreSubmissions, hasLength(2));
      expect(fakeFs.savedLoreSubmissions.last.id, 'saved_lore_1');
      expect(fakeFs.savedLoreSubmissions.last.status, ArtifactStatus.pending);
      expect(
        fakeFs.tpByClaimKey['create_realms_saved_lore_1'],
        CodexTruthPoints.logCreate,
      );
    },
  );

  testWidgets(
    'StudioWizardScreen supports dynamic anomaly class labels and archive displays/filters them',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      final level2User = AppUser(
        uid: 'user_dyn',
        email: 'dyn@codex.io',
        displayName: 'DynScribe',
        role: UserRole.reader,
        truthPoints: CodexTruthPoints.level2Threshold,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_dyn_studio'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(level2User)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            loreConfigProvider.overrideWith(
              (ref) => Stream.value(const LoreConfig()),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. The Silent Astrolabe'),
        'Ashen Bell',
      );
      final classField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Beneficial/Limited') ?? false),
      );
      await tester.enterText(classField, '???');
      await tester.pumpAndSettle();
      for (final preset in const [
        'Beneficial',
        'Harmless',
        'Cursed',
        'Dangerous',
      ]) {
        final chip = tester.widget<CodexChip>(
          find.widgetWithText(CodexChip, preset),
        );
        expect(chip.selected, isFalse);
      }
      expect(
        tester.widget<CodexChip>(find.widgetWithText(CodexChip, '???')).selected,
        isTrue,
      );

      await tester.enterText(classField, 'Cursed/Non-Discriminatory');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CodexChip>(find.widgetWithText(CodexChip, 'Cursed'))
            .selected,
        isTrue,
      );

      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('1920s London') ?? false),
        ),
        'Rome',
      );
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('Briefly describe') ?? false),
        ),
        'Summary text.',
      );
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('Where it was found') ?? false),
        ),
        'Recovery text.',
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(ChapterComposer),
          matching: find.byType(TextField),
        ),
        'Chapter text.',
      );
      await tester.pumpAndSettle();

      final submitBtn = find.text('Submit for review');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -1000),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeFs.savedArtifactSubmissions, hasLength(1));
      final submitted = fakeFs.savedArtifactSubmissions.last;
      expect(submitted.anomalyClass, AnomalyClass.cursed);
      expect(submitted.anomalyClassDisplay, 'Cursed/Non-Discriminatory');

      // Now verify ArtifactCard & ArtifactsArchivePage display and filter it cleanly.
      final published = submitted.copyWith(
        id: 'art_cursed_custom',
        artifactNumber: 42,
        status: ArtifactStatus.approved,
      );
      final benign = Artifact(
        id: 'art_ben_custom',
        artifactNumber: 43,
        title: 'Mercy Seal',
        anomalyClass: AnomalyClass.beneficial,
        anomalyClassLabel: 'Beneficial/Limited',
        historicalOrigin: 'Athens',
        discovererPerspective: 'Scribe',
        adventurerRecoveryNote: 'Safe.',
        clairvoyanceName: 'Seer',
        chapterContent: 'Body',
        authorId: 'u2',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );
      final unclassified = Artifact(
        id: 'art_unk_custom',
        artifactNumber: 44,
        title: 'The Alpha Prophecies',
        anomalyClass: AnomalyClass.cursed,
        anomalyClassLabel: '???',
        historicalOrigin: 'Outer Rim',
        discovererPerspective: 'Scribe',
        adventurerRecoveryNote: 'Unknown.',
        clairvoyanceName: 'Seer',
        chapterContent: 'Body',
        authorId: 'u3',
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026),
      );
      expect(unclassified.matchedBaseAnomalyClass, isNull);
      expect(unclassified.anomalyClassColor, AnomalyClass.unclassifiedColor);

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_dyn_archive'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(level2User)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([published, benign, unclassified]),
            ),
            loreConfigProvider.overrideWith(
              (ref) => Stream.value(const LoreConfig()),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(body: ArtifactsArchivePage()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final classDropdown = find.byKey(const ValueKey('archive_class_dropdown'));
      expect(find.text('Ashen Bell'), findsOneWidget);
      expect(find.text('Mercy Seal'), findsOneWidget);
      expect(find.text('The Alpha Prophecies'), findsOneWidget);
      expect(classDropdown, findsOneWidget);

      Future<void> selectClassOption(String label) async {
        await tester.ensureVisible(classDropdown);
        await tester.pumpAndSettle();
        await tester.tap(classDropdown);
        await tester.pumpAndSettle();
        final option = find.text(label).last;
        await tester.ensureVisible(option);
        await tester.pumpAndSettle();
        await tester.tap(option);
        await tester.pumpAndSettle();
      }

      // Choosing base tier 'Cursed' shows 'Cursed/Non-Discriminatory', NOT '???'.
      await selectClassOption('Cursed');
      expect(find.text('Class: Cursed'), findsOneWidget);
      expect(find.text('Ashen Bell'), findsOneWidget);
      expect(find.text('The Alpha Prophecies'), findsNothing);

      // Choosing base tier 'Beneficial' matches 'Beneficial/Limited'.
      await selectClassOption('Beneficial');
      expect(find.text('Mercy Seal'), findsOneWidget);
      expect(find.text('Ashen Bell'), findsNothing);
      expect(find.text('The Alpha Prophecies'), findsNothing);

      // Choosing dynamic '???' option matches independent non-category artifact.
      await selectClassOption('???');
      expect(find.text('The Alpha Prophecies'), findsOneWidget);
      expect(find.text('Ashen Bell'), findsNothing);
      expect(find.text('Mercy Seal'), findsNothing);

      // Choosing dynamic custom option matches 'Cursed/Non-Discriminatory'.
      await selectClassOption('Cursed/Non-Discriminatory');
      expect(find.text('Ashen Bell'), findsOneWidget);
      expect(find.text('Mercy Seal'), findsNothing);
      expect(find.text('The Alpha Prophecies'), findsNothing);

      // Resetting back to 'All classes' restores all entries.
      await selectClassOption('All classes');
      expect(find.text('Class: All'), findsOneWidget);
      expect(find.text('Mercy Seal'), findsOneWidget);
      expect(find.text('The Alpha Prophecies'), findsOneWidget);
    },
  );

  testWidgets(
    'ChapterComposer classifies specific letters & Data Corrupted and only Level 5+ can reveal them',
    (tester) async {
      final controller = CodexMarkupEditingController(
        text: 'Agent Vance breached Vault.',
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_classify_composer'),
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ChapterComposer(controller: controller),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Auto-mask specific letter/substring via Classify -> Mask Specific Letters…
      await tester.tap(find.text('🔒 Classify'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mask Specific Letters…'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('Specific letter(s)') ?? false),
        ),
        'Vance',
      );
      await tester.pumpAndSettle();
      expect(find.text('1 matching occurrence found'), findsOneWidget);
      await tester.tap(find.text('Mask (1)'));
      await tester.pumpAndSettle();
      expect(controller.text, 'Agent [fx=expunged]Vance[/fx] breached Vault.');

      // Highlight "Vault" and apply Data Corrupted (Lv.5+).
      final vaultStart = controller.text.indexOf('Vault');
      controller.selection = TextSelection(
        baseOffset: vaultStart,
        extentOffset: vaultStart + 5,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('🔒 Classify'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Data Corrupted (Lv.5+)'));
      await tester.pumpAndSettle();
      expect(
        controller.text,
        'Agent [fx=expunged]Vance[/fx] breached [fx=corrupted]Vault[/fx].',
      );

      final level4User = AppUser(
        uid: 'u_lv4',
        email: 'mod@codex.io',
        displayName: 'Inquisitor',
        role: UserRole.moderator,
        truthPoints: 100,
        createdAt: DateTime(2026),
      );
      expect(level4User.hierarchyLevel, 4);

      final level5User = AppUser(
        uid: 'u_lv5',
        email: 'overseer@codex.io',
        displayName: 'Overseer',
        role: UserRole.admin,
        truthPoints: 100,
        createdAt: DateTime(2026),
      );
      expect(level5User.hierarchyLevel, 5);

      final encodedStory = controller.text;

      // Level 4 user cannot reveal Data Expunged or Data Corrupted.
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_classify_lv4'),
          overrides: [
            currentUserProvider.overrideWith((ref) => Stream.value(level4User)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: CodexRichText(
                  content: encodedStory,
                  baseFontSize: 17,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('[DATA EXPUNGED]'), findsOneWidget);
      expect(find.textContaining('[DATA CORRUPTED'), findsOneWidget);
      expect(find.text('Vance'), findsNothing);
      expect(find.text('Vault'), findsNothing);

      await tester.tap(find.text('[DATA EXPUNGED]'));
      await tester.pumpAndSettle();
      expect(find.text('Vance'), findsNothing);
      expect(
        find.text('Clearance Level 5+ required to reveal classified data.'),
        findsOneWidget,
      );

      await tester.tap(find.textContaining('[DATA CORRUPTED'));
      await tester.pumpAndSettle();
      expect(find.text('Vault'), findsNothing);

      // Level 5 user CAN tap to reveal both classified spans.
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_classify_lv5'),
          overrides: [
            currentUserProvider.overrideWith((ref) => Stream.value(level5User)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: CodexRichText(
                  content: encodedStory,
                  baseFontSize: 17,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('[DATA EXPUNGED]'));
      await tester.pumpAndSettle();
      expect(find.text('Vance'), findsOneWidget);

      await tester.tap(find.textContaining('[DATA CORRUPTED'));
      await tester.pumpAndSettle();
      expect(find.text('Vault'), findsOneWidget);

      controller.dispose();
    },
  );

  testWidgets(
    'StudioWizardScreen customizes Description, Relic illustration, and Recovery titles, visibility, rich text, and redacted caption',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      final level2User = AppUser(
        uid: 'u_cust',
        email: 'cust@codex.io',
        displayName: 'Prophet',
        role: UserRole.reader,
        truthPoints: CodexTruthPoints.level2Threshold,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_custom_sections_studio'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(level2User)),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            loreConfigProvider.overrideWith((ref) => Stream.value(const LoreConfig())),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'e.g. The Silent Astrolabe'),
        'The Alpha Prophecies',
      );
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('Beneficial/Limited') ?? false),
        ),
        '???',
      );
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('1920s London') ?? false),
        ),
        '???',
      );

      // 1. Rename Description -> 'Prophetic Mandate'
      final renameDesc = find.byTooltip('Rename Description');
      await tester.ensureVisible(renameDesc);
      await tester.pumpAndSettle();
      await tester.tap(renameDesc);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Default: Description'),
        'Prophetic Mandate',
      );
      await tester.tap(find.text('Save Title'));
      await tester.pumpAndSettle();
      expect(find.text('1 · Prophetic Mandate'), findsOneWidget);

      // 2. Enter Description with rich classified markup and check inline Preview Ink
      final descField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Briefly describe') ?? false),
      );
      await tester.ensureVisible(descField);
      await tester.pumpAndSettle();
      await tester.enterText(descField, 'Dictates [fx=expunged]Absolute Law[/fx].');
      await tester.pumpAndSettle();

      // 3. Set custom redacted caption on Relic illustration
      final redactedCaptionField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Custom redacted caption') ?? false),
      );
      await tester.ensureVisible(redactedCaptionField);
      await tester.pumpAndSettle();
      await tester.enterText(redactedCaptionField, '[ASTRAL VISION SEALED]');
      await tester.pumpAndSettle();
      expect(find.text('[ASTRAL VISION SEALED]'), findsWidgets);

      // 4. Hide Adventurer recovery log so it is optional and omitted cleanly
      final hideRecovery = find.byTooltip('Hide Adventurer recovery log');
      await tester.ensureVisible(hideRecovery);
      await tester.pumpAndSettle();
      await tester.tap(hideRecovery);
      await tester.pumpAndSettle();
      expect(
        find.text('Hidden from readers for this story.'),
        findsOneWidget,
      );

      // Fill Discoverer POV chapter and submit even though Recovery is hidden/empty
      final chapField = find.descendant(
        of: find.byType(ChapterComposer),
        matching: find.byType(TextField),
      );
      await tester.ensureVisible(chapField);
      await tester.pumpAndSettle();
      await tester.enterText(chapField, 'The pages rewrite the heavens.');
      await tester.pumpAndSettle();

      // Add & customize Memorandums (custom section title, item title, rich classified text)
      final addMemoBtn = find.text('＋ Add Memorandum');
      await tester.ensureVisible(addMemoBtn);
      await tester.pumpAndSettle();
      await tester.tap(addMemoBtn);
      await tester.pumpAndSettle();

      final renameMemos = find.byTooltip('Rename Memorandums');
      await tester.ensureVisible(renameMemos);
      await tester.pumpAndSettle();
      await tester.tap(renameMemos);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Default: MEMORANDUMS'),
        'ARCHIVAL ADDENDA',
      );
      await tester.tap(find.text('Save Title'));
      await tester.pumpAndSettle();
      expect(find.text('ARCHIVAL ADDENDA'), findsOneWidget);

      final renameMemo1 = find.byTooltip('Rename memorandum 1');
      await tester.ensureVisible(renameMemo1);
      await tester.pumpAndSettle();
      await tester.tap(renameMemo1);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Default: MEMORANDUM 01'),
        'OVERSEER NOTE',
      );
      await tester.tap(find.text('Save Title'));
      await tester.pumpAndSettle();
      expect(find.text('OVERSEER NOTE'), findsOneWidget);

      final memoField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('agent report') ?? false),
      );
      await tester.ensureVisible(memoField);
      await tester.pumpAndSettle();
      await tester.enterText(memoField, 'Order [fx=corrupted]Null Directive[/fx].');
      await tester.pumpAndSettle();

      final submitBtn = find.text('Submit for review');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -1000),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeFs.savedArtifactSubmissions, hasLength(1));
      final saved = fakeFs.savedArtifactSubmissions.last;
      expect(saved.sectionTitles['description'], 'Prophetic Mandate');
      expect(saved.sectionTitles['memorandums'], 'ARCHIVAL ADDENDA');
      expect(saved.sectionTitles['memorandum_0'], 'OVERSEER NOTE');
      expect(saved.isSectionHidden(ArtifactSection.recovery), isTrue);
      expect(saved.customRedactedCaption, '[ASTRAL VISION SEALED]');

      // 5. Render in ReaderScreen: verifies custom title, rich expunged description,
      // custom redacted caption, and hidden recovery section.
      final published = saved.copyWith(
        id: 'art_alpha_custom',
        artifactNumber: 99,
        status: ArtifactStatus.approved,
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_custom_sections_reader'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(level2User)),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value([published])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: published),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Prophetic Mandate'), findsOneWidget);
      expect(find.text('[DATA EXPUNGED]'), findsOneWidget);
      expect(find.text('Absolute Law'), findsNothing);
      expect(find.text('[ASTRAL VISION SEALED]'), findsOneWidget);
      expect(find.text('ADVENTURER RECOVERY LOG'), findsNothing);
      expect(find.text('ARCHIVAL ADDENDA'), findsOneWidget);
      expect(find.text('OVERSEER NOTE'), findsOneWidget);
      expect(find.textContaining('[DATA CORRUPTED'), findsOneWidget);
      expect(find.text('Null Directive'), findsNothing);

      // 6. When Relic illustration & Memorandums are hidden, both are omitted too.
      final hiddenIllusAndMemos = published.copyWith(
        hiddenSections: const {
          ArtifactSection.recovery,
          ArtifactSection.illustration,
        },
        memorandumsHidden: true,
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_custom_sections_reader_hidden'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(level2User)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([hiddenIllusAndMemos]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: hiddenIllusAndMemos),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('[ASTRAL VISION SEALED]'), findsNothing);
      expect(find.byType(CorruptedVisionFallback), findsNothing);
      expect(find.text('ARCHIVAL ADDENDA'), findsNothing);
      expect(find.text('OVERSEER NOTE'), findsNothing);
    },
  );

  testWidgets(
    'FORMAT SELECTION bounds tall preview when long text is highlighted so options stay visible',
    (tester) async {
      final longLine = List.filled(18, '????????????????????').join('\n');
      final controller = CodexMarkupEditingController(text: longLine)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: longLine.length,
        );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_long_format_preview'),
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ChapterComposer(controller: controller),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.ancestor(
          of: find.textContaining('✦ Format "'),
          matching: find.byType(CodexIconPillButton),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('FORMAT SELECTION'), findsOneWidget);
      expect(find.text('FONT'), findsOneWidget);
      expect(find.text('SIZE'), findsOneWidget);

      final scrollRect = tester.getRect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(SingleChildScrollView),
        ).first,
      );
      expect(scrollRect.height, greaterThan(150));

      final previewRect = tester.getRect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(SingleChildScrollView),
        ).last,
      );
      expect(previewRect.height, lessThanOrEqualTo(115));

      controller.dispose();
    },
  );

  testWidgets(
    'StudioWizardScreen & ReaderScreen support GIF illustrations, custom fit/size/frame, Level 5+ veil, and rich captions',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      const gifBase64 =
          'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';
      final seedArtifact = Artifact(
        id: 'art_gif_seed',
        title: 'Living Grimoire',
        description: 'Cover moves on its own.',
        anomalyClass: AnomalyClass.cursed,
        historicalOrigin: 'Rome',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Vault IV.',
        clairvoyanceName: 'Seer',
        chapterContent: 'Full account.',
        stagedImageBase64: gifBase64,
        authorId: 'u_gif',
        status: ArtifactStatus.draft,
        updatedAt: DateTime(2026),
      );
      final level4User = AppUser(
        uid: 'u_lv4_img',
        email: 'lv4@codex.io',
        displayName: 'Inquisitor',
        role: UserRole.moderator,
        truthPoints: 100,
        createdAt: DateTime(2026),
      );
      final level5User = AppUser(
        uid: 'u_lv5_img',
        email: 'lv5@codex.io',
        displayName: 'Overseer',
        role: UserRole.admin,
        truthPoints: 100,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_gif_custom_studio'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(level4User)),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            loreConfigProvider.overrideWith((ref) => Stream.value(const LoreConfig())),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: StudioWizardScreen(initialArtifact: seedArtifact),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('GIF animated'), findsOneWidget);

      await tester.ensureVisible(find.widgetWithText(CodexChip, 'Fill Frame'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CodexChip, 'Fill Frame'));
      await tester.tap(find.widgetWithText(CodexChip, 'Tall'));
      await tester.tap(find.widgetWithText(CodexChip, 'Lv.5+ Sealed'));
      await tester.pumpAndSettle();

      final captionField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Image caption') ?? false),
      );
      await tester.ensureVisible(captionField);
      await tester.enterText(captionField, 'Fig. I — Sealed Cover');
      final capWidget = tester.widget<TextField>(captionField);
      capWidget.controller!.selection = const TextSelection(
        baseOffset: 9,
        extentOffset: 21,
      );
      await tester.pumpAndSettle();

      // Open ✦ Style & Effects right from the illustration caption toolbar.
      final styleBtn = find.descendant(
        of: find.byKey(const ValueKey(ArtifactSection.illustration)),
        matching: find.text('✦ Style & Effects'),
      );
      await tester.ensureVisible(styleBtn);
      await tester.tap(styleBtn);
      await tester.pumpAndSettle();
      final expungedChip = find.widgetWithText(CodexChip, 'Data Expunged');
      await tester.ensureVisible(expungedChip);
      await tester.pumpAndSettle();
      await tester.tap(expungedChip);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Styles'));
      await tester.pumpAndSettle();
      expect(
        capWidget.controller!.text,
        'Fig. I — [fx=expunged]Sealed Cover[/fx]',
      );

      final submitBtn = find.text('Submit for review');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -1000),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeFs.savedArtifactSubmissions, hasLength(1));
      final saved = fakeFs.savedArtifactSubmissions.last;
      expect(saved.illustrationFit, ArtifactImageFit.cover);
      expect(saved.illustrationSize, ArtifactImageSize.tall);
      expect(saved.illustrationFrame, ArtifactImageFrameStyle.classified);
      expect(
        saved.customIllustrationCaption,
        'Fig. I — [fx=expunged]Sealed Cover[/fx]',
      );

      final published = saved.copyWith(
        id: 'art_gif_pub',
        artifactNumber: 120,
        status: ArtifactStatus.approved,
      );

      // Level 4 reader cannot reveal classified visual or expunged caption.
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_gif_reader_lv4'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(level4User)),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value([published])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: published),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('LEVEL 5+ CLEARANCE REQUIRED'), findsOneWidget);
      expect(find.text('[DATA EXPUNGED]'), findsOneWidget);
      expect(find.text('Sealed Cover'), findsNothing);

      // Level 5 reader CAN tap to declassify both visual and caption.
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_gif_reader_lv5'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(level5User)),
            approvedArtifactsProvider.overrideWith((ref) => Stream.value([published])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: published),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('TAP TO DECLASSIFY'));
      await tester.pumpAndSettle();
      expect(find.textContaining('DECLASSIFIED · LV.5+'), findsOneWidget);
    },
  );

  testWidgets(
    'Heavily effect-stacked ReaderScreen renders CustomPaint waves, classified badges, and RepaintBoundary layers cleanly',
    (tester) async {
      final level3User = AppUser(
        uid: 'reader-fx-lv3',
        email: 'lv3@codex.test',
        displayName: 'Archivist Three',
        role: UserRole.reader,
        truthPoints: 100,
        createdAt: DateTime(2026),
      );

      final stackedArtifact = Artifact(
        id: 'art-stacked-fx',
        artifactNumber: 99,
        title: 'Stacked Effects Dossier',
        anomalyClass: AnomalyClass.dangerous,
        anomalyClassLabel: 'Omega/Stacked',
        historicalOrigin: '???',
        discovererPerspective: 'First-hand',
        clairvoyanceName: 'Archivist Three',
        authorId: 'reader-fx-lv3',
        description:
            'Core anomaly [fx=corrupted]unimaginable influence[/fx] dictating '
            '[fx=expunged]absolute law[/fx] with [fx=jumbled,glow]cipher text[/fx].',
        adventurerRecoveryNote:
            '[fx=jumbled,glow,shake,drift]First echo from broken timeline[/fx] '
            '[fx=expunged]hidden origin[/fx] [fx=wave,prismatic,flicker,breathe]ripple prism chant[/fx]',
        chapterContent:
            '[fx=glow,pulse]Opening verse[/fx] [fx=expunged]forbidden name[/fx] '
            '[fx=wave,glow,prismatic]singing horizon[/fx] [fx=caesar,flicker]shifted clause[/fx]',
        memorandums: const [
          '[fx=jumbled,glow]Long sealed runic passage[/fx] [fx=corrupted]breach marker[/fx]',
        ],
        status: ArtifactStatus.approved,
        updatedAt: DateTime(2026, 5, 1),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_stacked_fx_reader'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(level3User)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([stackedArtifact]),
            ),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: ReaderScreen(artifact: stackedArtifact),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Static & classified elements render cleanly with zero layout errors.
      expect(find.textContaining('0099'), findsWidgets);
      expect(find.text('[DATA EXPUNGED]'), findsWidgets);
      expect(find.textContaining('[DATA CORRUPTED'), findsWidgets);

      // Wave spans render via single-canvas CustomPaint + cached RepaintBoundary.
      expect(find.byType(CustomPaint), findsWidgets);
      expect(find.byType(RepaintBoundary), findsWidgets);

      // Unmount verifies shared AnimationController / ValueNotifier / TextPainter disposal.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'StudioWizardScreen & LoreEntryDetailScreen support dynamic Lore classification, add/rename/reorder/hide fields, and rich attributes across divisions',
    (tester) async {
      final fakeFs = _FakeCouncilFirestoreService();
      final level3User = AppUser(
        uid: 'u_lore_custom',
        email: 'lore@codex.test',
        displayName: 'Cartographer',
        role: UserRole.reader,
        truthPoints: 100,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_dynamic_lore_studio'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(level3User)),
            loreDivisionEntriesProvider(ArchiveDivision.realms)
                .overrideWith((ref) => Stream.value(const [])),
            loreDivisionEntriesProvider(ArchiveDivision.groupsOfInterest)
                .overrideWith((ref) => Stream.value(const [])),
            loreDivisionEntriesProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const StudioWizardScreen(
              initialDivision: ArchiveDivision.realms,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all dynamic controls render for Realm division.
      expect(find.text('Realm title'), findsOneWidget);
      expect(find.text('Classification (any or preset)'), findsOneWidget);
      expect(find.text('DYNAMIC ATTRIBUTES (4)'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter realm name...'),
        'Ashen Meridian',
      );
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('Enter any classification') ??
                  false),
        ),
        '???',
      );

      // Rename Planar Coordinate -> Astral Axis.
      final renameOrigin = find.byTooltip('Rename Planar Coordinate');
      await tester.ensureVisible(renameOrigin);
      await tester.tap(renameOrigin);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Default: Planar Coordinate'),
        'Astral Axis',
      );
      await tester.tap(find.text('Save Title'));
      await tester.pumpAndSettle();
      expect(find.text('Astral Axis'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter astral axis...'),
        'Horizon VII',
      );

      // Hide Entry Vector.
      final hideVector = find.byTooltip('Hide Entry Vector');
      await tester.ensureVisible(hideVector);
      await tester.tap(hideVector);
      await tester.pumpAndSettle();

      // Add a custom dynamic field: Temporal Drift.
      final addFieldBtn = find.text('＋ Add field');
      await tester.ensureVisible(addFieldBtn);
      await tester.tap(addFieldBtn);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              (w.decoration?.hintText?.contains('Temporal Drift') ?? false),
        ),
        'Temporal Drift',
      );
      await tester.tap(find.text('Add Field'));
      await tester.pumpAndSettle();

      expect(find.text('DYNAMIC ATTRIBUTES (5)'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Optional (Temporal Drift)'),
        '[fx=corrupted]Chrono Echo[/fx]',
      );

      // Rename Summary -> ORACLE BRIEF & enter rich text.
      final renameSummary = find.byTooltip('Rename Summary');
      await tester.ensureVisible(renameSummary);
      await tester.tap(renameSummary);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Default: SYNOPSIS'),
        'ORACLE BRIEF',
      );
      await tester.tap(find.text('Save Title'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(
          TextField,
          'Concise summary shown in the Archive index…',
        ),
        '[fx=glow]Shifting horizon[/fx]',
      );

      final chapterField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            (w.decoration?.hintText?.contains('Write in the first person') ??
                false),
      );
      await tester.ensureVisible(chapterField);
      await tester.enterText(chapterField, 'Full realm survey.');

      final submitBtn = find.text('Submit for review');
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -1000),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeFs.savedLoreSubmissions, hasLength(1));
      final saved = fakeFs.savedLoreSubmissions.last;
      expect(saved.classification, '???');
      expect(saved.resolvedOriginLabel, 'Astral Axis');
      expect(saved.resolvedSummaryTitle, 'ORACLE BRIEF');
      expect(saved.isFieldHidden('Entry Vector'), isTrue);
      expect(saved.attributes['Temporal Drift'], '[fx=corrupted]Chrono Echo[/fx]');

      // Render in LoreEntryDetailScreen and confirm custom titles + rich fields appear.
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_dynamic_lore_detail'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(level3User)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: LoreEntryDetailScreen(
              entry: saved.copyWith(entryCode: 'RLM-0007', status: ArtifactStatus.approved),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('???'), findsOneWidget);
      expect(find.text('Astral Axis'), findsOneWidget);
      expect(find.text('Temporal Drift'), findsOneWidget);
      expect(find.text('ORACLE BRIEF'), findsOneWidget);
      expect(find.textContaining('[DATA CORRUPTED'), findsWidgets);
    },
  );

  testWidgets(
    'Reader tutorial appears for new Level 1 user on Dashboard while Author tutorial stays locked until Level 2',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final seekerLevel1 = AppUser(
        uid: 'u_tut_1',
        displayName: 'New_Seeker',
        email: 'seeker@codex.org',
        role: UserRole.reader,
        truthPoints: 10,
        createdAt: DateTime(2026),
      );

      final sampleStory = Artifact(
        id: 'art_tut_0',
        artifactNumber: 0,
        title: 'The Alpha Prophecies',
        description: 'A primordial ledger etched onto obsidian leaves.',
        anomalyClass: AnomalyClass.cursed,
        anomalyClassLabel: '?',
        historicalOrigin: '???',
        discovererPerspective: 'Recovered intact in the lower vaults.',
        adventurerRecoveryNote: 'Handle with insulated gloves.',
        clairvoyanceName: 'Oracle Scribe',
        chapterContent: List.filled(
          18,
          'Long arcane chronicle line recounting the First Dawn in detail.',
        ).join('\n\n'),
        authorId: 'u_author_0',
        status: ArtifactStatus.approved,
        isOfficialCanon: true,
        upvotes: 2,
        updatedAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_reader_tutorial_level1'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith(
              (ref) => Stream.value(seekerLevel1),
            ),
            readerTutorialSeenProvider.overrideWith((ref) => false),
            authorTutorialSeenProvider.overrideWith((ref) => false),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value([sampleStory]),
            ),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1: Spotlight on real Artifacts portal card
      expect(find.text('READER TOUR · 01 · GRAND ARCHIVE'), findsOneWidget);
      expect(find.text('Choose an Archive Division'), findsOneWidget);

      await tester.tap(find.text('Artifacts'));
      await tester.pumpAndSettle();

      // Step 2: Search & Filter
      expect(find.text('READER TOUR · 02 · SEARCH & FILTER'), findsOneWidget);
      expect(find.text('Search & Filter Entries'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();

      // Step 3: Spotlight on first story card -> tap the real story card
      expect(find.text('READER TOUR · 03 · OPEN A STORY'), findsOneWidget);
      expect(find.text('Tap a Story to Read'), findsOneWidget);

      await tester.tap(find.text('The Alpha Prophecies'));
      await tester.pumpAndSettle();

      // Step 4: Inside ReaderScreen -> Read through entry
      expect(find.byType(ReaderScreen), findsOneWidget);
      expect(find.text('READER TOUR · 04 · FINISH READING'), findsOneWidget);
      expect(find.text('Read Through the Entry'), findsOneWidget);

      await tester.tap(find.text('Jump to Vote'));
      await tester.pumpAndSettle();

      // Step 5: Spotlight on Vote & Critique bar -> tap ▲ vote button
      expect(find.text('READER TOUR · 05 · VOTE & CRITIQUE'), findsOneWidget);
      expect(find.text('Vote & Critique This Story'), findsOneWidget);
      expect(find.text('Rate this chapter'), findsOneWidget);

      await tester.tap(find.text('▲'));
      await tester.pumpAndSettle();

      // Step 6: Popped ReaderScreen back to root tabs -> Vault step
      expect(find.text('READER TOUR · 06 · PERSONAL VAULT'), findsOneWidget);
      expect(find.byType(ReaderScreen), findsNothing);
      expect(find.text('Save Favorites to Vault'), findsOneWidget);

      await tester.tap(find.text('Open Vault'));
      await tester.pumpAndSettle();
      expect(
        find.text('READER TOUR · 07 · SANCTUM & SETTINGS'),
        findsOneWidget,
      );
      expect(find.text('Customize Reader & Guides'), findsOneWidget);

      await tester.tap(find.text('Open Sanctum'));
      await tester.pumpAndSettle();
      expect(find.text('READER TOUR · 08 · ABOUT US & ORDER'), findsOneWidget);
      expect(find.text('Discover the Codex Order'), findsOneWidget);

      await tester.tap(find.text('Open About Us'));
      await tester.pumpAndSettle();
      expect(find.text('READER TOUR · 09 · TAROT HIERARCHY'), findsOneWidget);
      expect(find.text('Explore Tarot Ranks & Callings'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('READER TOUR · 10 · LEVEL 2 UNLOCK'), findsOneWidget);
      expect(find.text('Earn Truth Points for Authorship'), findsOneWidget);

      await tester.tap(find.text('Finish Tour'));
      await tester.pumpAndSettle();

      // Author tour must NOT appear for Level 1 Seekers
      expect(find.textContaining('READER TOUR'), findsNothing);
      expect(find.textContaining('AUTHOR TOUR'), findsNothing);
      expect(find.text('GRAND ARCHIVE'), findsOneWidget);

      // Archive Hub exposes ? Guide replay button for interactive tour
      await tester.tap(find.text('? Guide'));
      await tester.pumpAndSettle();
      expect(find.text('Choose an Archive Division'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // Sanctum Settings exposes Reader Guide only (no Author Guide at Level 1)
      await tester.tap(find.text('Sanctum'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      final settingsReaderGuide = find.text('Reader & Navigation Guide');
      await tester.ensureVisible(settingsReaderGuide);
      await tester.pumpAndSettle();
      expect(settingsReaderGuide, findsOneWidget);
      expect(find.text('Author & Entry Guide'), findsNothing);

      // Launching Reader & Navigation Guide from Settings pops Settings & shows Archive
      await tester.tap(settingsReaderGuide);
      await tester.pumpAndSettle();
      expect(find.byType(SanctumSettingsScreen), findsNothing);
      expect(find.text('READER TOUR · 01 · GRAND ARCHIVE'), findsOneWidget);
      await tester.tap(find.text('Open Artifacts'));
      await tester.pumpAndSettle();
      expect(find.text('ARTIFACTS'), findsOneWidget);
      expect(find.text('READER TOUR · 02 · SEARCH & FILTER'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'Author tutorial appears automatically once user unlocks Level 2 and opens Clairvoyance Studio',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final userController = StreamController<AppUser?>.broadcast();
      addTearDown(userController.close);

      final level1Seeker = AppUser(
        uid: 'u_tut_2',
        displayName: 'Rising_Seeker',
        email: 'rising@codex.org',
        role: UserRole.reader,
        truthPoints: 10,
        createdAt: DateTime(2026),
      );
      final level2Seeker = AppUser(
        uid: 'u_tut_2',
        displayName: 'Rising_Seeker',
        email: 'rising@codex.org',
        role: UserRole.reader,
        truthPoints: 25,
        createdAt: DateTime(2026),
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_author_tutorial_unlock'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => userController.stream),
            readerTutorialSeenProvider.overrideWith((ref) => true),
            authorTutorialSeenProvider.overrideWith((ref) => false),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();
      userController.add(level1Seeker);
      await tester.pumpAndSettle();

      // At Level 1, Author tour is locked & Transcribe shows Level 2 gate
      expect(find.textContaining('AUTHOR TOUR'), findsNothing);
      await tester.tap(find.text('Transcribe'));
      await tester.pumpAndSettle();
      expect(find.text('INITIATION REQUIRED · LEVEL 2'), findsOneWidget);
      expect(find.text('? Guide'), findsNothing);

      // Crossing 25 TP unlocks Level 2 -> Interactive Author Tour starts
      userController.add(level2Seeker);
      await tester.pumpAndSettle();

      expect(find.text('AUTHOR TOUR · 01 · LEVEL 2 UNLOCKED'), findsOneWidget);
      expect(find.text('Enter Clairvoyance Studio'), findsOneWidget);

      // Tapping Open Transcribe enters Clairvoyance Studio & highlights queue filters
      await tester.tap(find.text('Open Transcribe'));
      await tester.pumpAndSettle();
      expect(find.text('AUTHOR TOUR · 02 · QUEUE FILTERS'), findsOneWidget);
      expect(find.text('Manage Drafts & Submissions'), findsOneWidget);
      expect(find.text('CLAIRVOYANCE STUDIO'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('AUTHOR TOUR · 03 · CREATE AN ENTRY'), findsOneWidget);
      expect(find.text('Launch the Entry Studio'), findsOneWidget);

      // Tapping the real highlighted ＋ New button opens StudioWizardScreen & advances tour
      await tester.tap(find.text('＋ New'));
      await tester.pumpAndSettle();
      expect(find.text('AUTHOR TOUR · 04 · DIVISION & IDENTITY'), findsOneWidget);
      expect(find.text('Choose Division, Class & Era'), findsOneWidget);
      expect(find.text('NEW TRANSCRIPTION'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('AUTHOR TOUR · 05 · STORYTELLING TOOLS'), findsOneWidget);
      expect(
        find.text('Arcane Ink, Classify & Reorder Tools'),
        findsOneWidget,
      );

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(
        find.text('AUTHOR TOUR · 06 · ARTWORK & ATMOSPHERE'),
        findsOneWidget,
      );
      expect(find.text('Relic Art, Backdrops & Memorandums'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('AUTHOR TOUR · 07 · SAVE OR SUBMIT'), findsOneWidget);
      expect(find.text('Save Drafts or Submit for Council'), findsOneWidget);

      await tester.tap(find.text('Start Writing'));
      await tester.pumpAndSettle();
      expect(find.textContaining('AUTHOR TOUR'), findsNothing);
      expect(find.text('NEW TRANSCRIPTION'), findsOneWidget);

      await tester.ensureVisible(find.text('‹ Cancel'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('‹ Cancel'));
      await tester.pumpAndSettle();

      // Transcribe header exposes ? Guide to replay Author Tour inside studio
      await tester.tap(find.text('? Guide'));
      await tester.pumpAndSettle();
      expect(find.text('AUTHOR TOUR · 02 · QUEUE FILTERS'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // Sanctum Settings now exposes both tutorials for Level 2+
      await tester.tap(find.text('Sanctum'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();

      final settingsAuthorGuide = find.text('Author & Entry Guide');
      await tester.ensureVisible(settingsAuthorGuide);
      await tester.pumpAndSettle();
      expect(settingsAuthorGuide, findsOneWidget);

      // Launching Author & Entry Guide from Settings pops Settings cleanly
      await tester.tap(settingsAuthorGuide);
      await tester.pumpAndSettle();
      expect(find.byType(SanctumSettingsScreen), findsNothing);
      expect(find.text('AUTHOR TOUR · 01 · LEVEL 2 UNLOCKED'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'ArtifactCard and ReaderScreen display separated upvote and downvote counts instead of combined net rating',
    (tester) async {
      final artStream = StreamController<Artifact?>.broadcast();
      addTearDown(artStream.close);

      final initialArtifact = _sampleArtifact(
        id: 'art_votes_sep',
        number: 0,
        title: 'The Alpha Prophecies',
        upvotes: 2,
        downvotes: 0,
      );
      final afterDownvote = initialArtifact.copyWith(upvotes: 2, downvotes: 1);

      final fakeFs = _FakeCouncilFirestoreService();
      final reader = AppUser(
        uid: 'u_voter_sep',
        displayName: 'Critic_Reader',
        email: 'critic@codex.org',
        role: UserRole.reader,
        createdAt: DateTime(2026),
      );

      // 1. ArtifactCard displays separated ▲ 2 and ▼ 1 counts (not combined +1)
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_sep_card'),
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Scaffold(
              body: ArtifactCard(artifact: afterDownvote, onTap: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('▲ 2'), findsOneWidget);
      expect(find.text('▼ 1'), findsOneWidget);
      expect(find.text('+1'), findsNothing);

      // 2. ReaderScreen displays separated ▲ 2 and ▼ 0 and updates downvotes independently
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_sep_reader'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => true),
            firestoreServiceProvider.overrideWith((ref) => fakeFs),
            currentUserProvider.overrideWith((ref) => Stream.value(reader)),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: StreamBuilder<Artifact?>(
              stream: artStream.stream,
              initialData: initialArtifact,
              builder: (context, snap) =>
                  ReaderScreen(artifact: snap.data ?? initialArtifact),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('▼'));
      await tester.pumpAndSettle();
      expect(find.text('▲ 2'), findsOneWidget);
      expect(find.text('▼ 0'), findsOneWidget);
      expect(find.text('+2'), findsNothing);

      await tester.tap(find.text('▼'));
      artStream.add(afterDownvote);
      await tester.pumpAndSettle();

      expect(find.text('▲ 2'), findsOneWidget);
      expect(find.text('▼ 1'), findsOneWidget);
    },
  );

  testWidgets(
    'Mobile fullscreen ChapterComposer moves compact formatting bar below enlarged TextField when keyboard is open',
    (tester) async {
      final ctrl = CodexMarkupEditingController();
      addTearDown(ctrl.dispose);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      Widget buildHarness() {
        return ProviderScope(
          key: const ValueKey('scope_mobile_kbd'),
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: CodexFullscreenEditorScreen(
              title: 'DOSSIER ENTRY',
              subtitle: 'Group of Interest narrative',
              controller: ctrl,
              richHeaderLabel: 'Dossier narrative',
            ),
          ),
        );
      }

      // 1. Keyboard closed: formatting toolbar sits ABOVE TextField and Tip is visible
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpWidget(buildHarness());
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Tip: Highlight words and tap'),
        findsOneWidget,
      );
      final formatAbove = tester.getRect(find.text('✦ Format'));
      final fieldClosed = tester.getRect(find.byType(TextField));
      expect(formatAbove.bottom, lessThanOrEqualTo(fieldClosed.top));

      // 2. Mobile keyboard open (simulated viewInsets): Tip hidden, compact toolbar moves BELOW TextField
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Tip: Highlight words and tap'),
        findsNothing,
      );
      final formatBelow = tester.getRect(find.text('✦ Format'));
      final fontBelow = tester.getRect(find.text('Font'));
      final fieldOpen = tester.getRect(find.byType(TextField));
      expect(formatBelow.top, greaterThanOrEqualTo(fieldOpen.bottom));
      expect(fontBelow.top, greaterThanOrEqualTo(fieldOpen.bottom));
      // Compact horizontal strip keeps options inline & leaves substantial height for typing
      expect((formatBelow.center.dy - fontBelow.center.dy).abs(), lessThan(4));
      expect(fieldOpen.height, greaterThan(250));
    },
  );

  testWidgets(
    'Web LandingScreen and Dashboard display Mobile APK download controls and trigger download on tap',
    (tester) async {
      var downloadCalls = 0;

      // 1. Native mode (codexIsWebProvider == false) hides download banners cleanly
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_dl_native'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            codexIsWebProvider.overrideWithValue(false),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LandingScreen), findsOneWidget);
      expect(find.text('⇩ Download the Mobile Version'), findsNothing);

      // 2. Web mode (codexIsWebProvider == true) shows Landing & Dashboard APK download actions
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_dl_web'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            codexIsWebProvider.overrideWithValue(true),
            codexApkDownloaderProvider.overrideWithValue(() {
              downloadCalls++;
              return true;
            }),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      final landingBtn = find.text('⇩ Download the Mobile Version');
      expect(landingBtn, findsOneWidget);
      await tester.ensureVisible(landingBtn);
      await tester.pumpAndSettle();
      await tester.tap(landingBtn);
      await tester.pumpAndSettle();
      expect(downloadCalls, 1);

      // Enter Dashboard -> ArchiveHubPage shows CodexMobileDownloadCard
      await tester.ensureVisible(find.text('Browse the Grand Archive'));
      await tester.tap(find.text('Browse the Grand Archive'));
      await tester.pumpAndSettle();

      final dashboardCard = find.text('Mobile Version (Android APK)');
      final dashboardBtn = find.text('⇩ Download Mobile Version');
      await tester.ensureVisible(dashboardBtn);
      await tester.pumpAndSettle();
      expect(dashboardCard, findsOneWidget);
      expect(dashboardBtn, findsOneWidget);

      await tester.tap(dashboardBtn);
      await tester.pumpAndSettle();
      expect(downloadCalls, 2);
    },
  );

  testWidgets(
    'Standalone app surfaces front update notification dialog and banners for newer GitHub release and downloads directly',
    (tester) async {
      final downloadedUrls = <String>[];
      final fakeClient = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'tag_name': 'v1.3.0',
            'name': 'Codex v1.3.0',
            'body': 'Direct APK auto-update support.',
            'html_url':
                'https://github.com/Mochizukku/Codex-Catalogue/releases/tag/v1.3.0',
            'draft': false,
            'assets': [
              {
                'name': 'app-release.apk',
                'browser_download_url':
                    'https://github.com/Mochizukku/Codex-Catalogue/releases/download/v1.3.0/app-release.apk',
                'size': 20971520,
              },
            ],
          }),
          200,
        ),
      );

      final fakeService = CodexAppUpdateService(
        client: fakeClient,
        versionReader: () async =>
            const CodexAppVersion(versionName: '1.0.0', buildNumber: 1),
        customDownloadRunner: (release, {onProgress}) async {
          downloadedUrls.add(release.apkDownloadUrl);
          onProgress?.call(0.5, 1024, 2048);
          onProgress?.call(1.0, 2048, 2048);
          return const CodexUpdateInstallResult(
            outcome: CodexUpdateInstallOutcome.installerLaunched,
            filePath: '/tmp/app-release.apk',
          );
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_standalone_update'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(null)),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            codexIsWebProvider.overrideWithValue(false),
            codexAutoUpdateEnabledProvider.overrideWithValue(true),
            appUpdateServiceProvider.overrideWithValue(fakeService),
          ],
          child: const CodexCatalogueApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Front modal notification appears immediately with direct download action.
      expect(find.byType(CodexAppUpdateDialog), findsOneWidget);
      expect(find.text('NEW CODEX UPDATE'), findsOneWidget);
      expect(find.text('Codex v1.3.0'), findsOneWidget);
      expect(find.text('⇩ Download & Update'), findsOneWidget);

      await tester.tap(find.text('⇩ Download & Update'));
      await tester.pumpAndSettle();
      expect(downloadedUrls, hasLength(1));
      expect(
        downloadedUrls.first,
        'https://github.com/Mochizukku/Codex-Catalogue/releases/download/v1.3.0/app-release.apk',
      );
      expect(
        find.text(
          'Package downloaded — confirm installation on your device prompt.',
        ),
        findsOneWidget,
      );

      // Tapping Later dismisses the dialog while keeping front banner on Landing & Dashboard.
      await tester.tap(find.text('Later'));
      await tester.pumpAndSettle();
      expect(find.byType(CodexAppUpdateDialog), findsNothing);
      expect(find.text('Update Available (v1.3.0)'), findsOneWidget);

      // Navigate into Dashboard -> ArchiveHubPage shows update banner at the front.
      await tester.ensureVisible(find.text('Browse the Grand Archive'));
      await tester.tap(find.text('Browse the Grand Archive'));
      await tester.pumpAndSettle();
      expect(find.text('Update Available (v1.3.0)'), findsOneWidget);

      await tester.tap(find.text('⇩ Download Update'));
      await tester.pumpAndSettle();
      expect(downloadedUrls, hasLength(2));
    },
  );

  testWidgets(
    'ChapterComposer flags and cleans orphan closing tags while CodexRichText omits broken closing tags cleanly',
    (tester) async {
      final controller = CodexMarkupEditingController(
        text:
            '[font=cinzel][size=xl][color=#A679CF]\n'
            '[fx=bold,wave]Nothing is true,[/fx][/color][/size][/font]\n'
            '[fx=scramble]??????[/fx][/color][/size][/font][fx=corrupted]Secret[/fx][/color][/size]\n'
            '[fx=wave]Everything is permitted[/fx] [fx=corrupted]Key[/fx][/size][/size]',
      );

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_broken_markup'),
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ChapterComposer(controller: controller),
                    const SizedBox(height: 16),
                    CodexRichText(
                      content: controller.text,
                      baseFontSize: 17,
                      viewerLevelOverride: 0,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Preview/Reader omits raw orphan [/color] / [/size] / [/font] text.
      expect(find.textContaining('[/color]', findRichText: true), findsOneWidget); // TextField raw text only
      expect(find.text('⚠ Fix Tags'), findsOneWidget);

      await tester.tap(find.text('⚠ Fix Tags'));
      await tester.pumpAndSettle();

      expect(CodexMarkup.hasBrokenTags(controller.text), isFalse);
      expect(find.text('⚠ Fix Tags'), findsNothing);
      expect(find.text('Cleaned stray markup tags.'), findsOneWidget);
    },
  );

  testWidgets(
    'CouncilScreen auto-focuses non-empty pending division and LoreDivisionPage renders CodexMarkup effects on cards',
    (tester) async {
      final pendingEntity = LoreEntry(
        id: 'pend_ent_card',
        division: ArchiveDivision.entities,
        entryCode: 'ENT-PENDING',
        title: 'Praeteritus?',
        classification: '?',
        originOrDomain: '[size=xl][fx=corrupted]Null[/fx][/size]',
        summary: '[fx=glitch]Unlisted echo[/fx]',
        dossierContent: 'Full entity log.',
        status: ArtifactStatus.pending,
        updatedAt: DateTime(2026),
      );

      final admin = AppUser(
        uid: 'u_overseer_council',
        displayName: 'ThirdTempest',
        email: 'overseer@codex.org',
        role: UserRole.admin,
        assignedLevel: 5,
        createdAt: DateTime(2026),
      );

      // 1. CouncilScreen opens straight into Entities (1) when Artifacts pending == 0
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_council_autofocus'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(admin)),
            pendingArtifactsProvider.overrideWith((ref) => Stream.value(const [])),
            approvedArtifactsProvider.overrideWith(
              (ref) => Stream.value(const []),
            ),
            for (final div in const [
              ArchiveDivision.realms,
              ArchiveDivision.groupsOfInterest,
            ]) ...[
              pendingLoreEntriesProvider(div)
                  .overrideWith((ref) => Stream.value(const [])),
              liveApprovedLoreEntriesProvider(div)
                  .overrideWith((ref) => Stream.value(const [])),
            ],
            pendingLoreEntriesProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value([pendingEntity])),
            liveApprovedLoreEntriesProvider(ArchiveDivision.entities)
                .overrideWith((ref) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const CouncilScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Praeteritus?'), findsOneWidget);
      expect(find.text('Pending (1)'), findsOneWidget);

      // Switching back to empty Artifacts offers quick jump pill to Entities (1)
      await tester.tap(find.textContaining('Artifacts'));
      await tester.pumpAndSettle();
      expect(find.text('No pending submissions.'), findsOneWidget);
      expect(find.text('Pending submissions in other divisions:'), findsOneWidget);
      expect(find.widgetWithText(CodexChip, '◈ Entities (1)'), findsAtLeastNWidgets(1));

      // 2. LoreDivisionPage cards render CodexMarkup effects instead of raw tags
      final approvedRealm = testLore(
        id: 'pub_rlm_fx',
        division: ArchiveDivision.realms,
        number: 0,
        title: 'Void of Reality',
        classification: '???',
        origin:
            '[size=xl][color=#A679CF][fx=bold,spaced,glitch,flicker]Anywhere[/fx][/color][/size]',
      ).copyWith(summary: '[fx=corrupted]Hidden Summary[/fx]');

      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('scope_lore_card_fx'),
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => false),
            currentUserProvider.overrideWith((ref) => Stream.value(admin)),
            loreDivisionEntriesProvider(ArchiveDivision.realms)
                .overrideWith((ref) => Stream.value([approvedRealm])),
          ],
          child: MaterialApp(
            theme: CodexTheme.build(CodexThemeMode.dark),
            home: const Scaffold(
              body: LoreDivisionPage(division: ArchiveDivision.realms),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Void of Reality'), findsOneWidget);
      expect(find.textContaining('[size=xl]', findRichText: true), findsNothing);
      expect(find.textContaining('[fx=corrupted]', findRichText: true), findsNothing);
      expect(find.textContaining('[DATA CORRUPTED'), findsOneWidget);
      expect(find.text('Anywhere'), findsOneWidget);
    },
  );
}

class _FakeCouncilFirestoreService implements FirestoreService {
  _FakeCouncilFirestoreService({this.onTruthPointsUpdated});

  @override
  final void Function(String userId, int newTruthPoints)? onTruthPointsUpdated;

  final List<String> retractedIds = [];
  final List<String> rejectedIds = [];
  final List<String> deletedIds = [];
  final List<int> approvedNumbers = [];
  final List<bool> approvedCanonFlags = [];
  final List<String> approvedLoreCodes = [];
  final List<(ArchiveDivision, String)> retractedLoreIds = [];
  final List<LoreEntry> savedLoreSubmissions = [];
  final List<Artifact> savedArtifactSubmissions = [];
  final List<FeaturedChapterEntry> featuredChapters = [];
  final List<({String uid, UserRole role, int? assignedLevel})>
  hierarchyUpdates = [];
  final List<({String uid, String branch})> sealedBranches = [];

  @override
  Future<void> backfillHierarchyRoster(List<AppUser> users) async {}

  @override
  Future<void> updateUserBranch({
    required AppUser user,
    required String branch,
  }) async {
    final trimmed = branch.trim();
    final level = user.hierarchyLevel;
    final allowed = switch (level) {
      2 => AppUser.level2Branches,
      3 => AppUser.level3Branches,
      _ => const <String>[],
    };
    if (!allowed.contains(trimmed)) {
      throw ArgumentError('Invalid branch "$trimmed" for level $level.');
    }
    final alreadySealed = level == 3 ? user.authorBranch : user.vanguardBranch;
    if (alreadySealed != null && allowed.contains(alreadySealed)) {
      throw StateError('Calling already sealed as $alreadySealed.');
    }
    sealedBranches.add((uid: user.uid, branch: trimmed));
  }

  @override
  Future<void> updateUserHierarchy({
    required AppUser actor,
    required AppUser target,
    required UserRole nextRole,
    required int? assignedLevel,
    String? customTitle,
  }) async {
    if (!actor.canAssignRole(nextRole)) {
      throw StateError('Forbidden role');
    }
    if (assignedLevel != null && !actor.canAssignLevel(assignedLevel)) {
      throw StateError('Forbidden level');
    }
    hierarchyUpdates.add((
      uid: target.uid,
      role: nextRole,
      assignedLevel: assignedLevel,
    ));
  }

  @override
  Future<void> saveFeaturedChapters(List<FeaturedChapterEntry> chapters) async {
    featuredChapters
      ..clear()
      ..addAll(chapters);
  }

  @override
  Future<void> removeFeaturedChapter(
    ArchiveDivision division,
    String entryId,
  ) async {
    featuredChapters.removeWhere(
      (f) => f.division == division && f.entryId == entryId,
    );
  }
  final List<Artifact> submittedArtifactRevisions = [];
  final List<String> rejectedArtifactRevisionIds = [];
  final Map<String, Artifact> artifactsById = {};
  final Map<String, LoreEntry> loreEntriesById = {};
  final Map<String, int> votesByKey = {};
  final Map<String, int> tpByClaimKey = {};
  int get totalAwardedTp => tpByClaimKey.values.fold(0, (a, b) => a + b);

  @override
  Stream<Artifact?> watchArtifactById(String id) =>
      Stream.value(artifactsById[id]);

  @override
  Stream<LoreEntry?> watchLoreEntryById(
    ArchiveDivision division,
    String entryId,
  ) => Stream.value(loreEntriesById[entryId]);

  @override
  Stream<int> watchUserVote(String artifactId, String userId) =>
      Stream.value(votesByKey['${artifactId}_$userId'] ?? 0);

  @override
  Future<int> castVote({
    required String artifactId,
    required String userId,
    required int voteValue,
  }) async {
    votesByKey['${artifactId}_$userId'] = voteValue;
    return awardTruthPointsOnce(
      userId: userId,
      claimKey: CodexTruthPoints.voteArtifactClaim(artifactId),
      points: CodexTruthPoints.voteArtifact,
    );
  }

  @override
  Future<int> awardTruthPointsOnce({
    required String userId,
    required String claimKey,
    required int points,
  }) async {
    if (tpByClaimKey.containsKey(claimKey)) return 0;
    tpByClaimKey[claimKey] = points;
    onTruthPointsUpdated?.call(userId, totalAwardedTp);
    return points;
  }

  @override
  Future<void> submitPublishedArtifactRevision(Artifact revised) async {
    submittedArtifactRevisions.add(revised);
  }

  @override
  Future<void> rejectArtifactRevision(String artifactId) async {
    rejectedArtifactRevisionIds.add(artifactId);
  }

  @override
  Future<String> saveLoreSubmission(LoreEntry entry) async {
    savedLoreSubmissions.add(entry);
    return 'saved_lore_1';
  }

  @override
  Future<String> saveSubmission(Artifact artifact) async {
    savedArtifactSubmissions.add(artifact);
    return 'saved_art_1';
  }

  @override
  Future<void> approveArtifact({
    required Artifact artifact,
    required int artifactNumber,
    required bool isOfficialCanon,
    String? committedRawUrl,
  }) async {
    approvedNumbers.add(artifactNumber);
    approvedCanonFlags.add(isOfficialCanon);
  }

  @override
  Future<void> approveLoreEntry({
    required LoreEntry entry,
    required int entryNumber,
    required bool isOfficialCanon,
  }) async {
    approvedLoreCodes.add(entry.division.formatNumberCode(entryNumber));
  }

  @override
  Future<void> retractLoreEntry(ArchiveDivision division, String entryId) async {
    retractedLoreIds.add((division, entryId));
  }

  @override
  Future<void> retractArtifact(String artifactId) async {
    retractedIds.add(artifactId);
  }

  @override
  Future<void> rejectArtifact(String artifactId) async {
    rejectedIds.add(artifactId);
  }

  @override
  Future<void> deleteArtifact(String artifactId) async {
    deletedIds.add(artifactId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
