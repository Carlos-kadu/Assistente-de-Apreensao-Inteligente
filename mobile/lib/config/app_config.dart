class AppConfig {
  const AppConfig._();

  // Configure with: --dart-define=API_BASE_URL=http://<host>:8000
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
}
