/// Inici de sessió amb Auth0, darrere una interfície petita perquè els tests
/// en puguin fer servir una de mentida. La implementació real és
/// Auth0AuthService (auth0_auth_service.dart); només es fa servir quan
/// `AppConfig.hasAuth0`.
abstract class AuthService {
  /// Recupera la sessió anterior. Al web, també acaba l'inici de sessió quan
  /// Auth0 torna a l'app després de [login]. Retorna true si hi ha sessió.
  Future<bool> restore();

  /// Obre la pantalla d'inici de sessió d'Auth0. Retorna true si ja hi ha
  /// sessió. Al web la pàgina va a Auth0 i en torna, i llavors és [restore]
  /// qui la recupera (aquí retorna false).
  Future<bool> login();

  Future<void> logout();

  /// El token d'accés per al backend (amb l'audience de l'API), renovat si
  /// cal; null si no hi ha sessió.
  Future<String?> accessToken();
}
