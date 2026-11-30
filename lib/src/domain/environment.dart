final class Environment {
  const Environment._();

  static const String baseUrl = String.fromEnvironment(
    'BASE_URL',
    defaultValue: 'https://url-shortener-server.onrender.com/api',
  );

  /// Local transcription server (see server/README.md).
  static const String transcriberUrl = String.fromEnvironment(
    'TRANSCRIBER_URL',
    defaultValue: 'http://127.0.0.1:8765',
  );

  static const bool isProduction = bool.fromEnvironment('IS_PRODUCTION');

  static const String faviconProxy = String.fromEnvironment(
    'FAVICON_PROXY',
    defaultValue: 'https://www.google.com/s2/favicons',
  );

  static String get ciCommitBranch => '';

  static String get ciCommitShortSha => '';

  static String get ciBuildDate => '';
}
