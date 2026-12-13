class Env {
  Env._();

  static const String defaultApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000/api/v1',
  );

  static String get apiBaseUrl => defaultApiBaseUrl;

  static const String firebaseApiKey =
      String.fromEnvironment('FIREBASE_API_KEY');
  static const String firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String firebaseSenderId =
      String.fromEnvironment('FIREBASE_SENDER_ID');
  static const String firebaseProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static bool get pushConfigured =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseSenderId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;

  static const String sentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const String sentryEnvironment =
      String.fromEnvironment('SENTRY_ENVIRONMENT');

  static const int connectTimeout = 15000;
  static const int receiveTimeout = 30000;

  static Uri get apiOrigin {
    final base = Uri.parse(apiBaseUrl);
    return Uri(scheme: base.scheme, host: base.host, port: base.port);
  }

  static String? resolveMediaUrl(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final value = url.trim();
    if (value.startsWith('data:')) return value;
    if (value.startsWith('/')) return apiOrigin.resolve(value).toString();
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme) return value;
    const localHosts = {'localhost', '127.0.0.1', '0.0.0.0'};
    if (localHosts.contains(uri.host)) {
      final origin = apiOrigin;
      return uri
          .replace(scheme: origin.scheme, host: origin.host, port: origin.port)
          .toString();
    }
    return value;
  }
}
