class EnvironmentSettings {
  const EnvironmentSettings({
    this.baseUrl = const String.fromEnvironment(
      'BASE_URL',
      defaultValue: 'https://url-shortener-server.onrender.com/api',
    ),
    this.transcriberUrl = const String.fromEnvironment(
      'TRANSCRIBER_URL',
      defaultValue: 'http://127.0.0.1:8765',
    ),
    this.transcriberServerDir = const String.fromEnvironment(
      'TRANSCRIBER_SERVER_DIR',
      defaultValue: 'server',
    ),
    this.isProduction = const bool.fromEnvironment('IS_PRODUCTION'),
    this.faviconProxy = const String.fromEnvironment(
      'FAVICON_PROXY',
      defaultValue: 'https://www.google.com/s2/favicons',
    ),
  });

  final String baseUrl;

  final String transcriberUrl;

  final String transcriberServerDir;

  final bool isProduction;

  final String faviconProxy;
}
