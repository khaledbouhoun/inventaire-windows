/// Build-time configuration, injected with
/// `--dart-define-from-file=config/env.json` (set it with `.\set-client.ps1`).
///
/// Same keys as the Android app: API_BASE_URL and API_KEY.
///
/// SECURITY: the API key is compiled into the .exe and can be extracted. It
/// only keeps casual traffic away from the API. See SECURITY.md.
class AppConfig {
  AppConfig._();

  static const String apiKey = String.fromEnvironment('API_KEY');

  /// Server of this client, e.g. https://wiffak.softel.dz/api.
  /// Empty or missing: the default server below.
  static const String _baseUrlOverride = String.fromEnvironment('API_BASE_URL');
  static const String _defaultBaseUrl = 'https://inventaire.zakawatt.com/api';

  static const String apiBaseUrl = _baseUrlOverride == '' ? _defaultBaseUrl : _baseUrlOverride;
}
