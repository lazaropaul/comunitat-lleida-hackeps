import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

/// Retorna el token d'accés d'Auth0, o null si no s'ha iniciat sessió.
typedef TokenProvider = Future<String?> Function();

/// Un error del backend, amb el codi que dona l'API (vegeu docs/api.md).
/// `toString` dona un missatge per mostrar a l'usuari.
class ApiException implements Exception {
  const ApiException(this.statusCode, this.code);

  /// 0 si no s'ha pogut connectar.
  final int statusCode;

  /// El `detail` de l'API quan és un codi (ex. `cannot_vote_own_report`).
  final String? code;

  bool get isUnauthorized => statusCode == 401;

  String get message => switch ((statusCode, code)) {
        (0, _) => 'No hi ha connexió amb el servidor',
        (422, 'no_speech') => 'No s\'ha sentit res. Torna-ho a provar més a prop del micròfon',
        (413, 'audio_too_large') => 'La nota de veu és massa llarga',
        (503, 'transcription_unavailable') => 'El dictat per veu no està disponible ara mateix',
        (502, 'transcription_failed') => 'No s\'ha pogut transcriure. Torna-ho a provar',
        (401, _) => 'Cal iniciar sessió',
        (403, 'onboarding_required') => 'Primer tria un nom d\'usuari',
        (403, _) => 'No tens permís per fer això',
        (404, 'reward_not_found') => 'Aquest premi ja no està disponible',
        (404, 'voucher_not_found') => 'Aquest val no existeix',
        (404, 'user_not_found') => 'Aquest usuari no existeix',
        (404, 'comment_not_found') => 'Aquest comentari ja no existeix',
        (404, 'share_not_found') => 'Aquesta publicació ja no existeix',
        (404, 'poi_not_found') => 'Aquest contenidor ja no existeix',
        (404, _) => 'Ja no existeix',
        (409, 'username_taken') => 'Aquest nom d\'usuari ja existeix',
        (409, 'not_enough_points') => 'No tens prou punts',
        (409, 'voucher_used') => 'Aquest val ja s\'ha fet servir',
        (409, 'voucher_expired') => 'Aquest val ha caducat',
        (409, 'poi_exists') => 'Aquest contenidor ja està afegit',
        (409, _) => 'Hi ha hagut un conflicte. Torna-ho a provar',
        (413, _) || (_, 'photo_too_large') => 'La foto és massa gran (màxim 10 MB)',
        (415, _) => 'Format de foto no admès (JPEG, PNG o WebP)',
        (422, 'cannot_vote_own_report') => 'No pots votar la teva pròpia incidència',
        (422, 'too_many_photos') => 'Massa fotos (màxim 6)',
        (422, 'action_is_automatic') => 'Aquests punts ja te\'ls dona l\'app automàticament',
        (422, 'invalid_qr') => 'Aquest QR no és vàlid',
        (422, 'qr_required') => 'Cal escanejar el QR del comerç',
        (422, 'neighborhood_required') => 'Primer tria el teu barri al perfil',
        (422, 'cannot_follow_yourself') => 'No et pots seguir a tu mateix',
        (422, 'username_required') => 'Cal un nom d\'usuari',
        (422, 'location_outside_lleida') => 'Ha de ser dins del terme municipal de Lleida',
        (422, _) => 'Hi ha dades que no són vàlides',
        (429, 'daily_limit_reached') => 'Ja has arribat al límit d\'avui per a aquesta acció',
        (429, 'place_used_recently') => 'Ja has fet servir aquest QR fa poc. Torna-ho a provar més tard',
        (429, _) => 'Massa intents seguits. Espera una mica',
        (503, 'auth_unavailable') => 'L\'inici de sessió no respon. Torna-ho a provar',
        _ => 'Error del servidor ($statusCode)',
      };

  @override
  String toString() => message;
}

/// L'únic lloc que parla amb el backend: hi posa l'adreça, el token i les
/// capçaleres, i converteix els errors en [ApiException].
class ApiClient {
  ApiClient({required String baseUrl, TokenProvider? token, http.Client? httpClient})
      : base = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'),
        _token = token,
        _http = httpClient ?? http.Client();

  final Uri base;
  final TokenProvider? _token;
  final http.Client _http;

  /// Les fotos vénen com a `/media/…`: hi afegeix l'adreça del backend.
  String? resolveUrl(String? url) => url == null ? null : base.resolve(url).toString();

  Uri _uri(String path, [Map<String, String>? query]) =>
      base.resolve(path.startsWith('/') ? path.substring(1) : path).replace(queryParameters: query);

  Future<Map<String, String>> _headers({bool json = false}) async {
    final token = await _token?.call();
    return {
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
      // Els túnels públics de VS Code mostren un avís als navegadors si no.
      if (base.host.endsWith('devtunnels.ms')) 'X-Tunnel-Skip-AntiPhishing-Page': 'true',
    };
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) async =>
      _send(() async => _http.get(_uri(path, query), headers: await _headers()));

  Future<dynamic> post(String path, [Object? body]) async => _send(() async =>
      _http.post(_uri(path), headers: await _headers(json: true), body: jsonEncode(body ?? {})));

  Future<dynamic> put(String path, [Object? body]) async => _send(() async =>
      _http.put(_uri(path), headers: await _headers(json: true), body: jsonEncode(body ?? {})));

  Future<dynamic> patch(String path, [Object? body]) async => _send(() async =>
      _http.patch(_uri(path), headers: await _headers(json: true), body: jsonEncode(body ?? {})));

  Future<dynamic> delete(String path) async =>
      _send(() async => _http.delete(_uri(path), headers: await _headers()));

  /// Puja fitxers com a `multipart/form-data` (ex. fotos al camp `files`).
  /// Envia fitxers en un formulari multipart. [fields] són camps de text del
  /// mateix formulari; [contentType], el tipus dels fitxers (si cal dir-lo).
  Future<dynamic> upload(
    String path,
    String field,
    List<(Uint8List, String)> files, {
    Map<String, String> fields = const {},
    MediaType? contentType,
  }) async =>
      _send(() async {
        final request = http.MultipartRequest('POST', _uri(path))
          ..headers.addAll(await _headers())
          ..fields.addAll(fields)
          ..files.addAll([
            for (final (bytes, filename) in files)
              http.MultipartFile.fromBytes(field, bytes, filename: filename, contentType: contentType),
          ]);
        return http.Response.fromStream(await _http.send(request));
      });

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    final http.Response response;
    try {
      response = await request();
    } catch (_) {
      throw const ApiException(0, null);
    }
    final body = response.body.isEmpty ? null : _decode(response);
    if (response.statusCode >= 200 && response.statusCode < 300) return body;
    final detail = body is Map ? body['detail'] : null;
    // Alguns codis porten detalls: "too_many_photos (max 6)" → too_many_photos.
    throw ApiException(response.statusCode, detail is String ? detail.split(' ').first : null);
  }

  static dynamic _decode(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } on FormatException {
      return null;
    }
  }
}
