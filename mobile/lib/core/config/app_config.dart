/// Build-time configuration, supplied with `--dart-define`.
///
/// Example:
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1`
class AppConfig {
  const AppConfig({required this.apiBaseUrl});

  /// Android emulator reaches the host machine through 10.0.2.2.
  static const String defaultApiBaseUrl = 'http://10.0.2.2:8000/api/v1';

  factory AppConfig.fromEnvironment() => const AppConfig(
    apiBaseUrl: String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: defaultApiBaseUrl,
    ),
  );

  final String apiBaseUrl;
}
