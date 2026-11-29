import 'package:auth0_flutter/auth0_flutter.dart' as native show Auth0;
import 'package:auth0_flutter/auth0_flutter_web.dart' as web show Auth0Web, CacheLocation;
import 'package:flutter/foundation.dart';

import 'auth_service.dart';

/// [AuthService] amb `auth0_flutter`.
///
/// - Mòbil: Universal Login al navegador del sistema; les credencials les desa
///   (i les renova amb el refresh token) el `credentialsManager` del paquet.
/// - Web: redirecció a Auth0 i tornada a l'app (`onLoad`). Les credencials es
///   guarden al `localStorage` perquè la sessió sobrevisqui en recarregar.
///
/// Tots dos demanen l'[audience] de l'API: si no, Auth0 dona un token que el
/// backend no accepta.
class Auth0AuthService implements AuthService {
  Auth0AuthService({
    required this.domain,
    required this.clientId,
    required this.audience,
    required this.scheme,
  });

  final String domain;
  final String clientId;
  final String audience;

  /// Esquema de la URL de tornada a Android (manifestPlaceholders `auth0Scheme`).
  final String scheme;

  late final native.Auth0 _native = native.Auth0(domain, clientId);
  late final web.Auth0Web _web =
      web.Auth0Web(domain, clientId, cacheLocation: web.CacheLocation.localStorage);

  Future<bool>? _restored;
  bool _signedIn = false;

  String? get _audience => audience.isEmpty ? null : audience;

  /// On torna Auth0 al web: l'arrel de l'app (ha de ser a "Allowed Callback URLs").
  static String get _webOrigin => Uri.base.origin;

  @override
  Future<bool> restore() => _restored ??= _restore();

  Future<bool> _restore() async {
    try {
      if (kIsWeb) {
        final credentials = await _web.onLoad(
          audience: _audience,
          cacheLocation: web.CacheLocation.localStorage,
          useRefreshTokens: true,
        );
        return _signedIn = credentials != null;
      }
      return _signedIn = await _native.credentialsManager.hasValidCredentials();
    } catch (e) {
      debugPrint('Auth0: no s\'ha pogut recuperar la sessió: $e');
      return _signedIn = false;
    }
  }

  @override
  Future<bool> login() async {
    if (kIsWeb) {
      await restore(); // el client web s'ha d'inicialitzar abans
      await _web.loginWithRedirect(redirectUrl: _webOrigin, audience: _audience);
      return false; // la pàgina se'n va a Auth0
    }
    await _native.webAuthentication(scheme: scheme).login(audience: _audience);
    return _signedIn = true;
  }

  @override
  Future<void> logout() async {
    _signedIn = false;
    if (kIsWeb) {
      await _web.logout(returnToUrl: _webOrigin);
      return;
    }
    try {
      // També tanca la sessió d'Auth0 al navegador, per poder entrar amb un altre compte.
      await _native.webAuthentication(scheme: scheme).logout();
    } catch (_) {
      await _native.credentialsManager.clearCredentials();
    }
  }

  @override
  Future<String?> accessToken() async {
    await restore();
    if (!_signedIn) return null;
    try {
      final credentials =
          kIsWeb ? await _web.credentials() : await _native.credentialsManager.credentials();
      return credentials.accessToken;
    } catch (e) {
      // Caducada i sense poder-la renovar: com si no hi hagués sessió.
      debugPrint('Auth0: sense token: $e');
      return null;
    }
  }
}
