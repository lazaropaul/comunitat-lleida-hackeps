import 'package:flutter/widgets.dart';

import '../../data/api/api_client.dart';
import '../../features/feed/models/user_profile.dart';
import 'auth_service.dart';

enum SessionStatus {
  /// Encara s'està recuperant la sessió anterior.
  starting,
  signedOut,

  /// Ha entrat a Auth0 però encara no té perfil: ha de triar nom d'usuari.
  needsOnboarding,
  signedIn,
}

/// Qui fa servir l'app amb el backend: la sessió d'Auth0 més el perfil de
/// `GET /me` (id, nom d'usuari, barri i permisos).
///
/// Sense [auth] (no hi ha AUTH0_DOMAIN / AUTH0_CLIENT_ID) sempre està
/// [SessionStatus.signedOut]: l'app llegeix del backend però no pot escriure-hi.
class SessionController extends ChangeNotifier {
  SessionController({required ApiClient api, this.auth}) : _api = api;

  final AuthService? auth;
  final ApiClient _api;

  /// El permís de l'Ajuntament (Auth0 RBAC): respondre i canviar l'estat de les incidències.
  static const staffPermission = 'reports:moderate';

  SessionStatus status = SessionStatus.starting;

  /// El perfil propi (null si no hi ha sessió o falta l'onboarding).
  UserSummary? user;
  Set<String> permissions = const {};

  /// S'està iniciant o tancant la sessió.
  bool busy = false;

  /// L'últim intent d'iniciar sessió ha fallat (o s'ha cancel·lat).
  bool signInFailed = false;

  bool get canSignIn => auth != null;
  bool get isSignedIn => status == SessionStatus.signedIn;

  /// L'id de l'usuari al backend, o null si no ha iniciat sessió.
  String? get userId => isSignedIn ? user?.id : null;
  bool get isStaff => isSignedIn && permissions.contains(staffPermission);

  /// Recupera la sessió en obrir l'app.
  Future<void> start() async {
    if (auth == null) return _set(SessionStatus.signedOut);
    try {
      if (await auth!.restore()) return await _loadMe();
    } catch (_) {}
    _set(SessionStatus.signedOut);
  }

  Future<void> signIn() async {
    if (auth == null || busy) return;
    busy = true;
    signInFailed = false;
    notifyListeners();
    try {
      if (await auth!.login()) await _loadMe();
    } catch (e) {
      debugPrint('Inici de sessió: $e');
      signInFailed = true;
    }
    busy = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    busy = true;
    notifyListeners();
    try {
      await auth?.logout();
    } catch (_) {}
    user = null;
    permissions = const {};
    busy = false;
    _set(SessionStatus.signedOut);
  }

  /// Torna a llegir `GET /me` (p. ex. després de canviar el perfil).
  Future<void> refresh() => _loadMe();

  Future<void> _loadMe() async {
    try {
      _applyMe(await _api.get('/me') as Map<String, dynamic>);
    } on ApiException catch (e) {
      debugPrint('GET /me: $e');
      signInFailed = !e.isUnauthorized;
      user = null;
      _set(SessionStatus.signedOut);
    }
  }

  void _applyMe(Map<String, dynamic> me) {
    permissions = {...?(me['permissions'] as List?)?.cast<String>()};
    final profile = me['user'] as Map<String, dynamic>?;
    if (me['needs_onboarding'] == true || profile == null) {
      user = null;
      return _set(SessionStatus.needsOnboarding);
    }
    user = UserSummary(
      id: profile['id'] as String,
      username: profile['username'] as String,
      displayName: profile['display_name'] as String?,
      avatarUrl: profile['avatar_url'] as String?,
      neighborhood: profile['neighborhood'] as String?,
    );
    _set(SessionStatus.signedIn);
  }

  /// Crea el perfil (`PUT /me`). Llança [ApiException] si falla; amb 409
  /// `username_taken`, el nom ja és d'algú altre.
  Future<void> completeOnboarding({
    required String username,
    String? displayName,
    String? neighborhood,
  }) async {
    final name = displayName?.trim() ?? '';
    final body = await _api.put('/me', {
      'username': normalizeUsername(username),
      if (name.isNotEmpty) 'display_name': name,
      'neighborhood': neighborhood,
    });
    _applyMe(body as Map<String, dynamic>);
  }

  // ---------------------------------------------------------------- noms d'usuari

  /// Com el backend: 3–30 caràcters, minúscules, números, `_` i `.`.
  static final usernamePattern = RegExp(r'^[a-z0-9_.]{3,30}$');

  /// El backend el passa a minúscules i en treu els espais dels extrems.
  static String normalizeUsername(String value) => value.trim().toLowerCase();
  static bool isValidUsername(String value) => usernamePattern.hasMatch(normalizeUsername(value));

  void _set(SessionStatus value) {
    status = value;
    notifyListeners();
  }
}

/// Fa arribar la sessió a tota l'app (també a les pantalles i fulls que
/// s'obren a sobre). Sense backend no n'hi ha: l'app funciona en local.
class SessionScope extends InheritedNotifier<SessionController> {
  const SessionScope({super.key, required SessionController session, required super.child})
      : super(notifier: session);

  /// La sessió, o null en mode local (sense API_BASE_URL).
  static SessionController? maybeOf(BuildContext context, {bool listen = true}) => listen
      ? context.dependOnInheritedWidgetOfExactType<SessionScope>()?.notifier
      : context.getInheritedWidgetOfExactType<SessionScope>()?.notifier;
}
