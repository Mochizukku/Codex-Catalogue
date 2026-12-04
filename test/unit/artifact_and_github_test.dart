import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:codex_catalouge/core/media/codex_image_processor.dart';
import 'package:codex_catalouge/core/theme/codex_tokens.dart';
import 'package:codex_catalouge/models/artifact.dart';
import 'package:codex_catalouge/services/github_image_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Artifact 4-digit numbering & auto-flagging', () {
    test('formats 4-digit codes with leading zeroes', () {
      expect(Artifact.formatFourDigitNumber(1), '0001');
      expect(Artifact.formatFourDigitNumber(91), '0091');
      expect(Artifact.formatFourDigitNumber(417), '0417');
      expect(Artifact.formatFourDigitNumber(9999), '9999');
    });

    test('validates 4-digit artifact numbers and reserved 0000 lore slot', () {
      expect(Artifact.isValidFourDigitNumber('0612'), isTrue);
      expect(Artifact.isValidFourDigitNumber('0001'), isTrue);
      expect(Artifact.isValidFourDigitNumber('612'), isFalse);
      expect(Artifact.isValidFourDigitNumber('0000'), isFalse);
      expect(
        Artifact.isValidFourDigitNumber('0000', allowReservedZero: true),
        isTrue,
      );
      expect(Artifact.isValidFourDigitNumber('abcd'), isFalse);
    });

    test(
      'auto-increments from 0001, skips 0000, and re-indexes remaining approved after retraction',
      () {
        Artifact buildArt(String id, int? num) => Artifact(
          id: id,
          artifactNumber: num,
          title: 'Log $id',
          anomalyClass: AnomalyClass.harmless,
          historicalOrigin: 'Era',
          discovererPerspective: 'POV',
          adventurerRecoveryNote: 'Note',
          clairvoyanceName: 'Seer',
          chapterContent: 'Body',
          authorId: 'u1',
          status: ArtifactStatus.approved,
          updatedAt: DateTime(2026),
        );

        // Empty or only reserved 0000 -> starts at 0001
        expect(Artifact.nextIncrementalNumber(const []), 1);
        expect(Artifact.nextIncrementalNumber([buildArt('lore', 0)]), 1);

        // Increments sequentially after existing numbered logs
        expect(
          Artifact.nextIncrementalNumber([
            buildArt('lore', 0),
            buildArt('a1', 1),
            buildArt('a2', 2),
          ]),
          3,
        );

        // Compact re-indexing shifts later approved logs into retracted slots
        // while keeping 0000 reserved lore entries untouched.
        final reindex = Artifact.computeApprovedReindex([
          buildArt('lore', 0),
          buildArt('a1', 1),
          buildArt('a3', 3),
          buildArt('a4', 4),
        ]);
        expect(reindex, {'a3': 2, 'a4': 3});
        expect(reindex.containsKey('lore'), isFalse);
      },
    );

    test('computes net rating and triggers flagged state at threshold', () {
      final flagged = Artifact(
        id: 'art_1',
        artifactNumber: 508,
        title: 'The Hollow Oar of Piraeus',
        anomalyClass: AnomalyClass.dangerous,
        historicalOrigin: 'Athens',
        discovererPerspective: 'Sailor',
        adventurerRecoveryNote: 'Recovered off Piraeus.',
        clairvoyanceName: 'Seer_1',
        chapterContent: 'The oar came up dripping.',
        authorId: 'u1',
        upvotes: 2,
        downvotes: 14,
        downvoteThreshold: -10,
        updatedAt: DateTime(2026),
      );
      expect(flagged.rating, -12);
      expect(flagged.signedRating, '−12');
      expect(flagged.bracketedCode, 'Artifact [0508]');
      expect(flagged.isFlagged, isTrue);
    });

    test(
      'serializes memorandums and merges pendingRevision overlay cleanly',
      () {
        final published = Artifact(
          id: 'art_rev',
          artifactNumber: 1,
          title: 'Original Bell',
          description: 'Initial log.',
          anomalyClass: AnomalyClass.harmless,
          historicalOrigin: 'Ancient Rome',
          discovererPerspective: 'Witness',
          adventurerRecoveryNote: 'Found dry.',
          clairvoyanceName: 'Scribe',
          chapterContent: 'Original body.',
          memorandums: const ['Initial Agent note.'],
          authorId: 'u_author',
          status: ArtifactStatus.approved,
          isOfficialCanon: true,
          updatedAt: DateTime(2026),
        );

        final edited = published.copyWith(
          title: 'Revised Bell',
          memorandums: const [
            'Initial Agent note.',
            'The Sages confirmed harmonic resonance under twilight.',
          ],
        );

        final staged = published.copyWith(
          hasPendingRevision: true,
          pendingRevision: edited.toRevisionPayload(),
        );
        final decoded = Artifact.fromMap('art_rev', staged.toMap());
        expect(decoded.title, 'Original Bell');
        expect(decoded.status, ArtifactStatus.approved);
        expect(decoded.artifactNumber, 1);
        expect(decoded.hasPendingRevision, isTrue);
        expect(decoded.memorandums, ['Initial Agent note.']);

        final merged = decoded.withPendingRevision();
        expect(merged.title, 'Revised Bell');
        expect(merged.artifactNumber, 1);
        expect(merged.status, ArtifactStatus.approved);
        expect(merged.memorandums, [
          'Initial Agent note.',
          'The Sages confirmed harmonic resonance under twilight.',
        ]);
      },
    );
  });

  group('GithubImageService', () {
    test('commits base64 image and returns persistent Raw URL', () async {
      late Uri capturedUri;
      late Map<String, dynamic> capturedBody;

      final mockClient = MockClient((req) async {
        capturedUri = req.url;
        capturedBody = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response('{"content":{"sha":"abc"}}', 201);
      });

      final service = GithubImageService(client: mockClient);
      final url = await service.commitRelicImage(
        artifactNumber: 612,
        base64Image: base64Encode([1, 2, 3]),
        overrideConfig: const GithubConfig(
          owner: 'codex-org',
          repo: 'codex-assets',
          branch: 'main',
          pat: 'github_pat_test',
        ),
      );

      expect(
        capturedUri.toString(),
        startsWith(
          'https://api.github.com/repos/codex-org/codex-assets/contents/relics/artifact_0612_',
        ),
      );
      expect(capturedBody['message'], 'Catalogued Artifact [0612]');
      expect(
        url,
        startsWith(
          'https://raw.githubusercontent.com/codex-org/codex-assets/main/relics/artifact_0612_',
        ),
      );
    });

    test('saveGlobalConfig shares config remotely and loadConfig prefers remote over empty local', () async {
      Map<String, dynamic>? storedRemote;
      final service = GithubImageService(
        remoteReader: () async => storedRemote,
        remoteWriter: (data) async => storedRemote = data,
      );

      expect(service.hasRemoteBackend, isTrue);

      await service.saveGlobalConfig(
        const GithubConfig(
          owner: '  codex-guild ',
          repo: ' relic-vault ',
          branch: '',
          pat: ' github_pat_global ',
        ),
      );

      expect(storedRemote, {
        'owner': 'codex-guild',
        'repo': 'relic-vault',
        'branch': 'main',
        'pat': 'github_pat_global',
      });

      final loaded = await service.loadConfig();
      expect(loaded.owner, 'codex-guild');
      expect(loaded.repo, 'relic-vault');
      expect(loaded.branch, 'main');
      expect(loaded.pat, 'github_pat_global');
      expect(loaded.isConfigured, isTrue);
    });

    test('loadConfig falls back gracefully when remote throws', () async {
      final service = GithubImageService(
        remoteReader: () async => throw StateError('network down'),
        remoteWriter: (_) async {},
      );

      final loaded = await service.loadConfig();
      expect(loaded.isConfigured, isFalse);
      expect(loaded.branch, 'main');
    });

    test('detects PNG extension and rejects oversized uploads', () async {
      late Uri capturedUri;
      final mockClient = MockClient((req) async {
        capturedUri = req.url;
        return http.Response('{"content":{"sha":"png1"}}', 201);
      });
      final service = GithubImageService(client: mockClient);

      final url = await service.commitRelicImage(
        artifactNumber: 77,
        base64Image: base64Encode([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A]),
        overrideConfig: const GithubConfig(
          owner: 'codex-org',
          repo: 'codex-assets',
          pat: 'ghp_test',
        ),
      );
      expect(capturedUri.toString(), endsWith('.png'));
      expect(url, endsWith('.png'));

      final oversized = Uint8List(CodexImageProcessor.hardCeilingBytes + 10);
      await expectLater(
        () => service.commitRelicImage(
          artifactNumber: 78,
          base64Image: base64Encode(oversized),
          overrideConfig: const GithubConfig(
            owner: 'codex-org',
            repo: 'codex-assets',
            pat: 'ghp_test',
          ),
        ),
        throwsStateError,
      );
    });
  });

  group('CodexImageProcessor', () {
    test('computeCropRect, computeScaledSize, and detectExtension', () {
      expect(
        CodexImageProcessor.computeCropRect(
          const Size(1200, 800),
          const Rect.fromLTWH(0.25, 0.25, 0.5, 0.5),
        ),
        const Rect.fromLTWH(300, 200, 600, 400),
      );
      expect(
        CodexImageProcessor.computeScaledSize(const Size(2048, 1024), 1024),
        const Size(1024, 512),
      );
      expect(
        CodexImageProcessor.detectExtension(
          Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
        ),
        'png',
      );
      expect(
        CodexImageProcessor.detectExtension(
          Uint8List.fromList([
            0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50,
          ]),
        ),
        'webp',
      );
      expect(
        CodexImageProcessor.detectExtension(Uint8List.fromList([0xFF, 0xD8])),
        'jpg',
      );
      expect(
        CodexImageProcessor.detectExtension(
          Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 0x39, 0x61]),
        ),
        'gif',
      );
      expect(
        CodexImageProcessor.detectExtension(
          Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 0x37, 0x61]),
        ),
        'gif',
      );
    });

    test('Artifact serializes illustration Fit, Size, Frame, and Caption cleanly', () {
      final art = Artifact(
        id: 'art_img_style',
        title: 'Bound Tome',
        anomalyClass: AnomalyClass.cursed,
        historicalOrigin: 'Rome',
        discovererPerspective: 'First-hand',
        adventurerRecoveryNote: 'Vault.',
        clairvoyanceName: 'Seer',
        chapterContent: 'Body',
        illustrationCaption: 'Fig. I — [fx=expunged]Forbidden Plate[/fx]',
        illustrationFit: ArtifactImageFit.cover,
        illustrationSize: ArtifactImageSize.tall,
        illustrationFrame: ArtifactImageFrameStyle.classified,
        authorId: 'u1',
        updatedAt: DateTime(2026),
      );
      final decoded = Artifact.fromMap('art_img_style', art.toMap());
      expect(
        decoded.customIllustrationCaption,
        'Fig. I — [fx=expunged]Forbidden Plate[/fx]',
      );
      expect(decoded.illustrationFit, ArtifactImageFit.cover);
      expect(decoded.illustrationSize, ArtifactImageSize.tall);
      expect(decoded.illustrationFrame, ArtifactImageFrameStyle.classified);

      final revised = decoded.copyWith(
        hasPendingRevision: true,
        pendingRevision: {
          'illustrationFit': 'contain',
          'illustrationSize': 'compact',
          'illustrationFrame': 'minimal',
          'illustrationCaption': '',
        },
      ).withPendingRevision();
      expect(revised.illustrationFit, ArtifactImageFit.contain);
      expect(revised.illustrationSize, ArtifactImageSize.compact);
      expect(revised.illustrationFrame, ArtifactImageFrameStyle.minimal);
      expect(revised.customIllustrationCaption, isNull);
    });

    testWidgets('preserves animated GIF bytes full-frame and crops GIF when cropped', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final gifBytes = base64Decode(
          'R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7',
        );
        final kept = await CodexImageProcessor.prepareForStorage(gifBytes);
        expect(kept.extension, 'gif');
        expect(kept.bytes, gifBytes);

        // Cropping a sub-region extracts static PNG cleanly.
        final cropped = await CodexImageProcessor.prepareForStorage(
          gifBytes,
          normalizedCropRect: const Rect.fromLTWH(0.1, 0.1, 0.8, 0.8),
        );
        expect(cropped.extension, 'png');
      });
    });

    testWidgets('crops and downscales generated PNG within storage budget', (
      tester,
    ) async {
      await tester.runAsync(() async {
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec);
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, 1200, 800),
          Paint()..color = const Color(0xFF223344),
        );
        final pic = rec.endRecording();
        final img = await pic.toImage(1200, 800);
        final rawData = await img.toByteData(format: ui.ImageByteFormat.png);
        pic.dispose();
        img.dispose();

        final rawBytes = rawData!.buffer.asUint8List();
        final prepared = await CodexImageProcessor.prepareForStorage(
          rawBytes,
          normalizedCropRect: const Rect.fromLTWH(0.25, 0.0, 0.5, 0.5),
        );
        expect(prepared.width, 600);
        expect(prepared.height, 400);
        expect(prepared.extension, 'png');
        expect(
          prepared.byteLength,
          lessThanOrEqualTo(CodexImageProcessor.maxStoredBytes),
        );
      });
    });
  });
}
