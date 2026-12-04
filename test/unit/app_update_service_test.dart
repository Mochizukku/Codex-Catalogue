import 'dart:convert';

import 'package:codex_catalouge/services/app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('CodexAppVersion', () {
    test('parses release tags and compares semantic + build numbers', () {
      final v100 = CodexAppVersion.parse('v1.0.0+1');
      final v101 = CodexAppVersion.parse('v1.0.1');
      final v110 = CodexAppVersion.parse('1.1.0');
      final v100Build2 = CodexAppVersion.parse('v1.0.0+2');

      expect(v100.versionName, '1.0.0');
      expect(v100.buildNumber, 1);
      expect(v101.isNewerThan(v100), isTrue);
      expect(v110.isNewerThan(v101), isTrue);
      expect(v100Build2.isNewerThan(v100), isTrue);
      expect(v100.isNewerThan(v101), isFalse);
      expect(v100.isNewerThan(v100), isFalse);
    });
  });

  group('CodexAppUpdateService', () {
    test('returns latest GitHub APK release when remote version is newer', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.toString(), kCodexGithubLatestReleaseApi);
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.2.0',
            'name': 'Celestial Archive v1.2.0',
            'body': '- Improved ARCANA X throne card\n- In-app update support',
            'html_url':
                'https://github.com/Mochizukku/Codex-Catalogue/releases/tag/v1.2.0',
            'draft': false,
            'assets': [
              {
                'name': 'app-release.apk',
                'browser_download_url':
                    'https://github.com/Mochizukku/Codex-Catalogue/releases/download/v1.2.0/app-release.apk',
                'size': 26214400,
              },
            ],
          }),
          200,
        );
      });

      final service = CodexAppUpdateService(
        client: mockClient,
        versionReader: () async =>
            const CodexAppVersion(versionName: '1.0.0', buildNumber: 1),
      );

      final release = await service.checkForUpdate();
      expect(release, isNotNull);
      expect(release!.tagName, 'v1.2.0');
      expect(release.title, 'Celestial Archive v1.2.0');
      expect(release.formattedSize, '25.0 MB');
      expect(
        release.apkDownloadUrl,
        'https://github.com/Mochizukku/Codex-Catalogue/releases/download/v1.2.0/app-release.apk',
      );
    });

    test('returns null when installed version is up to date or release is draft', () async {
      final sameClient = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'tag_name': 'v1.0.0',
            'draft': false,
            'assets': [],
          }),
          200,
        ),
      );

      final service = CodexAppUpdateService(
        client: sameClient,
        versionReader: () async =>
            const CodexAppVersion(versionName: '1.0.0', buildNumber: 1),
      );

      expect(await service.checkForUpdate(), isNull);
    });
  });
}
