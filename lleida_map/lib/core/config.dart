import 'package:flutter/foundation.dart';

/// Configuració de l'app, des de `--dart-define` (o `--dart-define-from-file`).
///
/// Totes les dades de l'app vénen del backend. Sense `API_BASE_URL`, l'app
/// parla amb el backend de desenvolupament de l'ordinador
/// ([localDevBaseUrl]), així `flutter run` sense res més ja funciona. Les
/// versions publicades reben `API_BASE_URL` del desplegament (vegeu
/// docs/deployment.md).
///
/// ```bash
/// flutter run --dart-define=API_BASE_URL=https://api.example.cat
/// ```
class AppConfig {
  const AppConfig._();

  /// El port del backend de desenvolupament (vegeu docs/local-run.md).
  static const localDevPort = 8080;

  /// `API_BASE_URL` tal com s'ha donat (buit si no).
  static const definedApiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Adreça del backend, sense `/` al final. Ex.: `https://api.example.cat`.
  static String get apiBaseUrl =>
      resolveApiBaseUrl(definedApiBaseUrl, isWeb: kIsWeb, platform: defaultTargetPlatform);

  /// [defined] si n'hi ha; si no, el backend local de [localDevBaseUrl].
  static String resolveApiBaseUrl(String defined, {required bool isWeb, required TargetPlatform platform}) {
    final url = defined.trim();
    return url.isNotEmpty ? url : localDevBaseUrl(isWeb: isWeb, platform: platform);
  }

  /// El backend que corre a l'ordinador de desenvolupament. L'emulador
  /// d'Android hi arriba per `10.0.2.2` (el seu `127.0.0.1` és l'emulador
  /// mateix); el web, l'escriptori i el simulador d'iOS, per `127.0.0.1`.
  static String localDevBaseUrl({required bool isWeb, required TargetPlatform platform}) =>
      !isWeb && platform == TargetPlatform.android
          ? 'http://10.0.2.2:$localDevPort'
          : 'http://127.0.0.1:$localDevPort';

  static const auth0Domain = String.fromEnvironment('AUTH0_DOMAIN');
  static const auth0ClientId = String.fromEnvironment('AUTH0_CLIENT_ID');
  static const auth0Audience = String.fromEnvironment('AUTH0_AUDIENCE');

  /// Esquema de la URL de tornada d'Auth0 a Android. Ha de coincidir amb
  /// `auth0Scheme` d'android/app/build.gradle.kts (vegeu docs/auth-flow.md).
  static const auth0Scheme = String.fromEnvironment('AUTH0_SCHEME', defaultValue: 'lleidacivic');

  /// Les dades es llegeixen i es desen al backend. Sempre és cert a l'app:
  /// les classes locals i d'exemple (LocalIncidentRepository,
  /// DemoFeedRepository…) només les fan servir els tests.
  static bool get useApi => apiBaseUrl.isNotEmpty;

  /// Hi ha prou dades per iniciar sessió amb Auth0.
  static bool get hasAuth0 => auth0Domain.isNotEmpty && auth0ClientId.isNotEmpty;
}
