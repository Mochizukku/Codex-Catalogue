import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../core/media/codex_image_processor.dart';
import '../models/artifact.dart';

class GithubConfig {
  const GithubConfig({
    required this.owner,
    required this.repo,
    this.branch = 'main',
    required this.pat,
  });

  final String owner;
  final String repo;
  final String branch;
  final String pat;

  bool get isConfigured =>
      owner.trim().isNotEmpty &&
      repo.trim().isNotEmpty &&
      pat.trim().isNotEmpty;

  String get normalizedBranch =>
      branch.trim().isEmpty ? 'main' : branch.trim();

  Map<String, dynamic> toMap() => {
    'owner': owner.trim(),
    'repo': repo.trim(),
    'branch': normalizedBranch,
    'pat': pat.trim(),
  };

  factory GithubConfig.fromMap(Map<String, dynamic> map) {
    final rawBranch = (map['branch'] as String?)?.trim() ?? '';
    return GithubConfig(
      owner: (map['owner'] as String?)?.trim() ?? '',
      repo: (map['repo'] as String?)?.trim() ?? '',
      branch: rawBranch.isEmpty ? 'main' : rawBranch,
      pat: (map['pat'] as String?)?.trim() ?? '',
    );
  }
}

typedef GithubRemoteConfigReader = Future<Map<String, dynamic>?> Function();
typedef GithubRemoteConfigWriter =
    Future<void> Function(Map<String, dynamic> data);

class GithubImageService {
  GithubImageService({
    http.Client? client,
    FlutterSecureStorage? storage,
    this.firestore,
    this.remoteReader,
    this.remoteWriter,
  }) : _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage();

  final http.Client _client;
  final FlutterSecureStorage _storage;
  final FirebaseFirestore? firestore;
  final GithubRemoteConfigReader? remoteReader;
  final GithubRemoteConfigWriter? remoteWriter;

  static const _secretsCollection = 'admin_secrets';
  static const _githubDocId = 'github';

  static const _kOwner = 'gh_owner';
  static const _kRepo = 'gh_repo';
  static const _kBranch = 'gh_branch';
  static const _kPat = 'gh_pat';

  bool get hasRemoteBackend =>
      firestore != null || (remoteReader != null && remoteWriter != null);

  Future<void> saveLocalConfig(GithubConfig config) async {
    await _storage.write(key: _kOwner, value: config.owner.trim());
    await _storage.write(key: _kRepo, value: config.repo.trim());
    await _storage.write(key: _kBranch, value: config.normalizedBranch);
    await _storage.write(key: _kPat, value: config.pat.trim());
  }

  /// Persists the shared GitHub repository configuration to Firestore
  /// `admin_secrets/github` (Admin-only per rules) and mirrors it locally.
  Future<void> saveGlobalConfig(GithubConfig config) async {
    final payload = {
      ...config.toMap(),
      if (remoteWriter == null) 'updatedAt': FieldValue.serverTimestamp(),
    };
    if (remoteWriter != null) {
      await remoteWriter!(payload);
    } else if (firestore != null) {
      await firestore!
          .collection(_secretsCollection)
          .doc(_githubDocId)
          .set(payload, SetOptions(merge: true));
    }
    try {
      await saveLocalConfig(config);
    } catch (_) {
      // Local secure storage is a fallback cache; ignore unavailable channels.
    }
  }

  Future<GithubConfig> _readLocalConfig() async {
    try {
      final owner = await _storage.read(key: _kOwner) ?? '';
      final repo = await _storage.read(key: _kRepo) ?? '';
      final branch = await _storage.read(key: _kBranch) ?? 'main';
      final pat = await _storage.read(key: _kPat) ?? '';
      return GithubConfig(
        owner: owner,
        repo: repo,
        branch: branch.trim().isEmpty ? 'main' : branch.trim(),
        pat: pat,
      );
    } catch (_) {
      return const GithubConfig(owner: '', repo: '', pat: '');
    }
  }

  /// Loads the shared global config from `admin_secrets/github` when
  /// available, falling back to device-local secure storage.
  Future<GithubConfig> loadConfig() async {
    Map<String, dynamic>? remoteData;
    try {
      if (remoteReader != null) {
        remoteData = await remoteReader!();
      } else if (firestore != null) {
        final snap = await firestore!
            .collection(_secretsCollection)
            .doc(_githubDocId)
            .get();
        remoteData = snap.data();
      }
    } catch (_) {
      // Fall back to local config if Firestore is unreachable or denied.
    }

    if (remoteData != null) {
      final remote = GithubConfig.fromMap(remoteData);
      if (remote.isConfigured) {
        return remote;
      }
      final local = await _readLocalConfig();
      return local.isConfigured ? local : remote;
    }

    return _readLocalConfig();
  }

  Future<String> commitRelicImage({
    required int artifactNumber,
    required String base64Image,
    GithubConfig? overrideConfig,
  }) async {
    final cfg = overrideConfig ?? await loadConfig();
    if (!cfg.isConfigured) {
      throw StateError(
        'GitHub repository & fine-grained PAT are not configured. Set them in Sanctum or admin_secrets/github.',
      );
    }

    final cleanBase64 =
        base64Image.contains(',')
            ? base64Image.split(',').last.trim()
            : base64Image.trim();
    final rawBytes = base64Decode(cleanBase64);
    if (rawBytes.lengthInBytes > CodexImageProcessor.hardCeilingBytes) {
      throw StateError(
        'Relic image exceeds the ${CodexImageProcessor.formatByteSize(CodexImageProcessor.hardCeilingBytes)} storage limit.',
      );
    }
    final ext = CodexImageProcessor.detectExtension(rawBytes);
    final fourDigit = Artifact.formatFourDigitNumber(artifactNumber);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = 'relics/artifact_${fourDigit}_$timestamp.$ext';
    final uri = Uri.parse(
      'https://api.github.com/repos/${cfg.owner.trim()}/${cfg.repo.trim()}/contents/$path',
    );

    final response = await _client.put(
      uri,
      headers: {
        'Authorization': 'Bearer ${cfg.pat.trim()}',
        'Accept': 'application/vnd.github+json',
        'Content-Type': 'application/json',
        'X-GitHub-Api-Version': '2022-11-28',
      },
      body: jsonEncode({
        'message': 'Catalogued Artifact [$fourDigit]',
        'content': cleanBase64,
        'branch': cfg.branch.trim(),
      }),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw StateError(
        'GitHub commit failed (${response.statusCode}): ${response.body}',
      );
    }

    return 'https://raw.githubusercontent.com/${cfg.owner.trim()}/${cfg.repo.trim()}/${cfg.branch.trim()}/$path';
  }
}
