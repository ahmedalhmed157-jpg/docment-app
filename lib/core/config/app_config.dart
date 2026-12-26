/// App-level configuration.
///
/// No API key is embedded in this app. Supply one at build/run time with:
///
/// ```sh
/// flutter run --dart-define=GEMINI_API_KEY=...
/// flutter build apk --release --dart-define=GEMINI_API_KEY=...
/// ```
///
/// For Web (or any public build), prefer a small proxy such as the included
/// Cloudflare Worker so the key stays on the server:
///
/// ```sh
/// flutter build web --release \
///   --dart-define=GEMINI_PROXY_URL=https://your-worker.workers.dev
/// ```
///
/// A client-side key is still inspectable in the built binary. For production,
/// proxy Gemini calls through a backend that enforces quota and restrictions.
class AppConfig {
  AppConfig._();

  static const String _placeholderGeminiApiKey = 'YOUR_GEMINI_API_KEY';

  static const String geminiApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );

  /// Default deployed Cloudflare Worker. Kept in source so builds without an
  /// explicit --dart-define still have working OCR (including older CI).
  static const String _defaultGeminiProxyUrl =
      'https://docment-ocr-proxy.docment-ahmed.workers.dev';

  /// Optional Cloudflare Worker (or any compatible proxy) URL. When set, OCR
  /// requests go here instead of directly to Google and no key is bundled.
  static const String geminiProxyUrl = String.fromEnvironment(
    'GEMINI_PROXY_URL',
    defaultValue: _defaultGeminiProxyUrl,
  );

  static bool isConfigured(String value) {
    final key = value.trim();
    return key.isNotEmpty && key != _placeholderGeminiApiKey;
  }

  /// Accepts deployed HTTPS workers and local `wrangler dev` addresses.
  static bool isProxyConfigured(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.host.isEmpty) return false;
    if (uri.scheme == 'https') return true;
    return uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1');
  }

  static String normalizeProxyUrl(String value) =>
      value.trim().replaceFirst(RegExp(r'/+$'), '');

  static bool get isGeminiApiKeyConfigured => isConfigured(geminiApiKey);

  static bool get isGeminiProxyConfigured => isProxyConfigured(geminiProxyUrl);

  /// True when either a direct key or a proxy is available for OCR.
  static bool get isOcrConfigured =>
      isGeminiProxyConfigured || isGeminiApiKeyConfigured;

  /// Public web/app download page. Used by the in-app "download app" button.
  static const String appDownloadUrl = String.fromEnvironment(
    'APP_DOWNLOAD_URL',
    defaultValue: 'https://github.com/ahmedalhmed157-jpg/docment-releases/releases/download/v1.2.0/app-release.apk',
  );

  /// JSON manifest used for update checks.
  /// Example: {"version":"1.0.0","build":1,"url":"https://.../docment.apk","notes":"..."}
  static const String appUpdateManifestUrl = String.fromEnvironment(
    'APP_UPDATE_MANIFEST_URL',
    defaultValue: 'https://docment-app-3k6.pages.dev/update.json',
  );

  static const String appVersion = '1.2.0';
  static const int appBuildNumber = 16;
  static const String androidPackageName = 'com.ahmed.docment';
}
