import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../core/platform/codex_app_download.dart';

/// Compile-time / fallback version matching pubspec.yaml.
const String kCodexFallbackAppVersion = String.fromEnvironment(
  'CODEX_APP_VERSION',
  defaultValue: '1.0.0',
);
const int kCodexFallbackBuildNumber = int.fromEnvironment(
  'CODEX_BUILD_NUMBER',
  defaultValue: 1,
);

/// GitHub Releases latest endpoint for Codex Catalogue APK distribution.
const String kCodexGithubLatestReleaseApi =
    'https://api.github.com/repos/Mochizukku/Codex-Catalogue/releases/latest';

/// GitHub Releases web page fallback if direct APK install is unavailable.
const String kCodexGithubReleasesPageUrl =
    'https://github.com/Mochizukku/Codex-Catalogue/releases/latest';

/// Parsed semantic version + optional build number.
@immutable
class CodexAppVersion {
  const CodexAppVersion({
    required this.versionName,
    this.buildNumber = 0,
  });

  final String versionName;
  final int buildNumber;

  /// Parses tags like `v1.2.3`, `1.2.3+4`, or `v1.2.3-beta.1+5`.
  factory CodexAppVersion.parse(String raw, {int? buildNumberOverride}) {
    final trimmed = raw.trim();
    final noPrefix = trimmed.startsWith('v') || trimmed.startsWith('V')
        ? trimmed.substring(1)
        : trimmed;
    final plusIndex = noPrefix.indexOf('+');
    final basePart = plusIndex >= 0
        ? noPrefix.substring(0, plusIndex)
        : noPrefix;
    final buildPart = plusIndex >= 0
        ? int.tryParse(noPrefix.substring(plusIndex + 1).trim())
        : null;
    final cleanSemver = basePart.split('-').first.trim();
    return CodexAppVersion(
      versionName: cleanSemver.isEmpty ? '0.0.0' : cleanSemver,
      buildNumber: buildNumberOverride ?? buildPart ?? 0,
    );
  }

  List<int> get _segments {
    final parts = versionName.split('.');
    int segmentAt(int index) {
      if (index >= parts.length) return 0;
      final digits = RegExp(r'\d+').firstMatch(parts[index])?.group(0);
      return int.tryParse(digits ?? '') ?? 0;
    }

    return [segmentAt(0), segmentAt(1), segmentAt(2)];
  }

  /// Returns `true` when this version is strictly newer than [other].
  bool isNewerThan(CodexAppVersion other) {
    final a = _segments;
    final b = other._segments;
    for (var i = 0; i < 3; i++) {
      if (a[i] != b[i]) return a[i] > b[i];
    }
    if (buildNumber > 0 && other.buildNumber > 0) {
      return buildNumber > other.buildNumber;
    }
    return false;
  }

  String get displayLabel => 'v$versionName';

  @override
  bool operator ==(Object other) =>
      other is CodexAppVersion &&
      other.versionName == versionName &&
      other.buildNumber == buildNumber;

  @override
  int get hashCode => Object.hash(versionName, buildNumber);
}

/// Metadata describing an available GitHub APK release.
@immutable
class CodexAppRelease {
  const CodexAppRelease({
    required this.tagName,
    required this.version,
    required this.title,
    required this.notes,
    required this.apkDownloadUrl,
    required this.releasePageUrl,
    this.assetSizeBytes,
    this.publishedAt,
  });

  final String tagName;
  final CodexAppVersion version;
  final String title;
  final String notes;
  final String apkDownloadUrl;
  final String releasePageUrl;
  final int? assetSizeBytes;
  final DateTime? publishedAt;

  String? get formattedSize {
    final bytes = assetSizeBytes;
    if (bytes == null || bytes <= 0) return null;
    final mb = bytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    final kb = bytes / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }
}

/// Callback signatures for injecting platform/network hooks in tests.
typedef CodexVersionReader = Future<CodexAppVersion> Function();
typedef CodexApkInstaller = Future<bool> Function(String filePath);
typedef CodexExternalUrlOpener = Future<bool> Function(String url);
typedef CodexUpdateProgressCallback =
    void Function(double? progress, int receivedBytes, int? totalBytes);
typedef CodexApkDownloadRunner =
    Future<CodexUpdateInstallResult> Function(
      CodexAppRelease release, {
      CodexUpdateProgressCallback? onProgress,
    });

enum CodexUpdateInstallOutcome {
  installerLaunched,
  openedBrowserFallback,
  failed,
}

@immutable
class CodexUpdateInstallResult {
  const CodexUpdateInstallResult({
    required this.outcome,
    this.filePath,
    this.errorMessage,
  });

  final CodexUpdateInstallOutcome outcome;
  final String? filePath;
  final String? errorMessage;

  bool get succeeded => outcome != CodexUpdateInstallOutcome.failed;
}

/// Checks GitHub Releases for newer standalone APK builds and installs them.
class CodexAppUpdateService {
  CodexAppUpdateService({
    http.Client? client,
    this._versionReader,
    this._apkInstaller,
    this._externalUrlOpener,
    this._customDownloadRunner,
    this._isAndroidOverride,
  }) : _client = client ?? http.Client();

  static const MethodChannel _channel = MethodChannel(
    'com.thirdtempest.codexcatalouge/app_update',
  );
  static const Duration _requestTimeout = Duration(seconds: 6);
  static const Duration _downloadTimeout = Duration(minutes: 5);

  final http.Client _client;
  final CodexVersionReader? _versionReader;
  final CodexApkInstaller? _apkInstaller;
  final CodexExternalUrlOpener? _externalUrlOpener;
  final CodexApkDownloadRunner? _customDownloadRunner;
  final bool? _isAndroidOverride;

  bool get _isAndroid =>
      _isAndroidOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  Future<CodexAppVersion> getInstalledVersion() async {
    final override = _versionReader;
    if (override != null) return override();

    if (_isAndroid) {
      try {
        final raw = await _channel.invokeMapMethod<String, dynamic>(
          'getAppVersion',
        );
        final name = raw?['versionName']?.toString();
        final code = raw?['buildNumber'];
        if (name != null && name.trim().isNotEmpty) {
          return CodexAppVersion.parse(
            name,
            buildNumberOverride: code is int
                ? code
                : int.tryParse(code?.toString() ?? ''),
          );
        }
      } catch (_) {
        // Fallback cleanly to compile-time constants in tests / unsupported hosts.
      }
    }
    return const CodexAppVersion(
      versionName: kCodexFallbackAppVersion,
      buildNumber: kCodexFallbackBuildNumber,
    );
  }

  /// Queries GitHub's latest release endpoint. Returns `null` when up-to-date
  /// or when checking throws unless [rethrowErrors] is `true`.
  Future<CodexAppRelease?> checkForUpdate({bool rethrowErrors = false}) async {
    try {
      final current = await getInstalledVersion();
      final response = await _client
          .get(
            Uri.parse(kCodexGithubLatestReleaseApi),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
            },
          )
          .timeout(_requestTimeout);

      if (response.statusCode != 200) {
        if (rethrowErrors) {
          throw Exception('Release check returned HTTP ${response.statusCode}');
        }
        return null;
      }

      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) return null;
      if (payload['draft'] == true) return null;

      final tagName = payload['tag_name']?.toString().trim() ?? '';
      if (tagName.isEmpty) return null;

      final remoteVersion = CodexAppVersion.parse(tagName);
      if (!remoteVersion.isNewerThan(current)) return null;

      final assets = payload['assets'];
      String? apkUrl;
      int? assetSize;
      if (assets is List) {
        for (final item in assets.whereType<Map<String, dynamic>>()) {
          final name = item['name']?.toString().toLowerCase() ?? '';
          if (name.endsWith('.apk')) {
            apkUrl = item['browser_download_url']?.toString();
            final sizeVal = item['size'];
            assetSize = sizeVal is int ? sizeVal : int.tryParse('$sizeVal');
            break;
          }
        }
      }

      final title = payload['name']?.toString().trim();
      final releaseUrl =
          payload['html_url']?.toString().trim() ?? kCodexGithubReleasesPageUrl;
      final publishedRaw = payload['published_at']?.toString();

      return CodexAppRelease(
        tagName: tagName,
        version: remoteVersion,
        title: (title == null || title.isEmpty)
            ? 'Codex Catalogue ${remoteVersion.displayLabel}'
            : title,
        notes: (payload['body']?.toString() ?? '').trim(),
        apkDownloadUrl: (apkUrl != null && apkUrl.isNotEmpty)
            ? apkUrl
            : kCodexAndroidApkUrl,
        releasePageUrl: releaseUrl.isEmpty
            ? kCodexGithubReleasesPageUrl
            : releaseUrl,
        assetSizeBytes: assetSize,
        publishedAt: publishedRaw == null
            ? null
            : DateTime.tryParse(publishedRaw),
      );
    } catch (e) {
      if (rethrowErrors) rethrow;
      debugPrint('Update check skipped: $e');
      return null;
    }
  }

  /// Downloads [release] APK to app cache and launches the Android installer,
  /// or opens the download URL in browser on non-Android standalone hosts.
  Future<CodexUpdateInstallResult> downloadAndInstallUpdate(
    CodexAppRelease release, {
    CodexUpdateProgressCallback? onProgress,
  }) async {
    final customRunner = _customDownloadRunner;
    if (customRunner != null) {
      return customRunner(release, onProgress: onProgress);
    }

    if (!_isAndroid) {
      final opened = await openExternalUrl(release.apkDownloadUrl);
      if (opened) {
        return const CodexUpdateInstallResult(
          outcome: CodexUpdateInstallOutcome.openedBrowserFallback,
        );
      }
      return const CodexUpdateInstallResult(
        outcome: CodexUpdateInstallOutcome.failed,
        errorMessage: 'Unable to open release download link on this device.',
      );
    }

    IOSink? sink;
    try {
      final req = http.Request('GET', Uri.parse(release.apkDownloadUrl));
      final streamed = await _client.send(req).timeout(_downloadTimeout);
      if (streamed.statusCode < 200 || streamed.statusCode >= 300) {
        return CodexUpdateInstallResult(
          outcome: CodexUpdateInstallOutcome.failed,
          errorMessage: 'Download failed (HTTP ${streamed.statusCode}).',
        );
      }

      final cacheDir = await getTemporaryDirectory();
      final updatesDir = Directory(
        '${cacheDir.path}${Platform.pathSeparator}updates',
      );
      if (!await updatesDir.exists()) {
        await updatesDir.create(recursive: true);
      }
      final safeTag = release.tagName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final targetFile = File(
        '${updatesDir.path}${Platform.pathSeparator}codex-catalogue-$safeTag.apk',
      );
      sink = targetFile.openWrite();

      final total = streamed.contentLength ?? release.assetSizeBytes;
      var received = 0;
      await for (final chunk in streamed.stream.timeout(_downloadTimeout)) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(
          (total != null && total > 0) ? (received / total).clamp(0.0, 1.0) : null,
          received,
          total,
        );
      }
      await sink.flush();
      await sink.close();
      sink = null;

      if (received <= 0) {
        return const CodexUpdateInstallResult(
          outcome: CodexUpdateInstallOutcome.failed,
          errorMessage: 'Downloaded update package was empty.',
        );
      }

      final installed = await _launchAndroidInstaller(targetFile.path);
      if (installed) {
        return CodexUpdateInstallResult(
          outcome: CodexUpdateInstallOutcome.installerLaunched,
          filePath: targetFile.path,
        );
      }

      final opened = await openExternalUrl(release.apkDownloadUrl);
      if (opened) {
        return CodexUpdateInstallResult(
          outcome: CodexUpdateInstallOutcome.openedBrowserFallback,
          filePath: targetFile.path,
        );
      }

      return const CodexUpdateInstallResult(
        outcome: CodexUpdateInstallOutcome.failed,
        errorMessage: 'Could not launch Android package installer.',
      );
    } catch (e) {
      debugPrint('APK download/install error: $e');
      return CodexUpdateInstallResult(
        outcome: CodexUpdateInstallOutcome.failed,
        errorMessage: 'Update download failed: $e',
      );
    } finally {
      await sink?.close();
    }
  }

  Future<bool> _launchAndroidInstaller(String filePath) async {
    final override = _apkInstaller;
    if (override != null) return override(filePath);
    try {
      final result = await _channel.invokeMethod<bool>('installApk', {
        'filePath': filePath,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('installApk channel failed: $e');
      return false;
    }
  }

  Future<bool> openExternalUrl(String url) async {
    final override = _externalUrlOpener;
    if (override != null) return override(url);
    try {
      final result = await _channel.invokeMethod<bool>('openUrl', {
        'url': url,
      });
      return result ?? false;
    } catch (e) {
      debugPrint('openUrl channel failed: $e');
      return false;
    }
  }
}
