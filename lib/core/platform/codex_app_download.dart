import 'codex_app_download_stub.dart'
    if (dart.library.js_interop) 'codex_app_download_web.dart'
    as impl;

/// Direct download link to the latest published Android release APK.
const String kCodexAndroidApkUrl =
    'https://github.com/Mochizukku/Codex-Catalogue/releases/latest/download/app-release.apk';

/// Initiates an immediate browser download for the Android release APK on web.
/// Returns `true` when the browser download was triggered.
bool triggerCodexApkDownload([String url = kCodexAndroidApkUrl]) =>
    impl.triggerApkDownloadImpl(url);
