/// Compile-time OAuth configuration loaded exclusively via `--dart-define`.
///
/// No client IDs or client secrets are ever hardcoded in source files.
abstract final class OAuthConfig {
  /// Desktop (Windows/macOS/Linux) OAuth 2.0 Client ID.
  static const String desktopClientId = String.fromEnvironment(
    'QUIRE_GOOGLE_DESKTOP_CLIENT_ID',
  );

  /// Desktop (Windows/macOS/Linux) OAuth 2.0 Client Secret (optional for some
  /// public desktop flows, required by Google Cloud Desktop App credentials).
  static const String desktopClientSecret = String.fromEnvironment(
    'QUIRE_GOOGLE_DESKTOP_CLIENT_SECRET',
  );

  /// Android server/web client ID passed to `GoogleSignIn.initialize`.
  /// Required on Android when `google-services.json` / `default_web_client_id`
  /// is absent (use your Google Cloud **Web application** OAuth 2.0 Client ID).
  static const String androidServerClientId = String.fromEnvironment(
    'QUIRE_GOOGLE_ANDROID_SERVER_CLIENT_ID',
  );

  static bool get hasDesktopCredentials => desktopClientId.trim().isNotEmpty;

  static bool get hasAndroidServerClientId =>
      androidServerClientId.trim().isNotEmpty;

  static const String setupHint =
      'Configure your Google Cloud OAuth credentials (drive.file scope):\n'
      '• Android (required without google-services.json): register your package name '
      '& SHA-1 in Google Cloud Console, and pass your Web client ID via '
      '--dart-define=QUIRE_GOOGLE_ANDROID_SERVER_CLIENT_ID=….\n'
      '• Windows: run/build with '
      '--dart-define=QUIRE_GOOGLE_DESKTOP_CLIENT_ID=… '
      '--dart-define=QUIRE_GOOGLE_DESKTOP_CLIENT_SECRET=….';
}
