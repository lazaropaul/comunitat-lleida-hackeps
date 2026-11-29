/// Configuració de l'app, des de `--dart-define` (o `--dart-define-from-file`).
///
/// Sense `API_BASE_URL`, l'app funciona sola amb les dades del dispositiu i les
/// d'exemple. Amb ella, les incidències del mapa vénen del backend.
///
/// ```bash
/// flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8080
/// ```
class AppConfig {
  const AppConfig._();

  /// Adreça del backend, sense `/` al final. Ex.: `https://api.example.cat`.
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const auth0Domain = String.fromEnvironment('AUTH0_DOMAIN');
  static const auth0ClientId = String.fromEnvironment('AUTH0_CLIENT_ID');
  static const auth0Audience = String.fromEnvironment('AUTH0_AUDIENCE');

  /// Esquema de la URL de tornada d'Auth0 a Android. Ha de coincidir amb
  /// `auth0Scheme` d'android/app/build.gradle.kts (vegeu docs/auth-flow.md).
  static const auth0Scheme = String.fromEnvironment('AUTH0_SCHEME', defaultValue: 'lleidacivic');

  /// Les incidències es llegeixen i es desen al backend.
  static bool get useApi => apiBaseUrl.isNotEmpty;

  /// Hi ha prou dades per iniciar sessió amb Auth0.
  static bool get hasAuth0 => auth0Domain.isNotEmpty && auth0ClientId.isNotEmpty;
}
