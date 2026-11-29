import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart' show MediaType;

import '../../l10n/app_localizations.dart';
import '../../l10n/dates.dart';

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

  /// El missatge en català (el que fan servir els tests i els registres).
  String get message => localized(catalanL10n);

  /// El missatge per a l'usuari, en l'idioma de l'app.
  String localized(AppLocalizations l) => switch ((statusCode, code)) {
        (0, _) => l.apiErrorOffline,
        (401, _) => l.apiErrorSignIn,
        (403, 'onboarding_required') => l.apiErrorOnboarding,
        (403, _) => l.apiErrorForbidden,
        (404, 'reward_not_found') => l.apiErrorRewardGone,
        (404, 'voucher_not_found') => l.apiErrorVoucherMissing,
        (404, 'user_not_found') => l.apiErrorUserMissing,
        (404, 'comment_not_found') => l.apiErrorCommentGone,
        (404, 'share_not_found') => l.apiErrorShareGone,
        (404, 'poi_not_found') => l.apiErrorPoiGone,
        (404, _) => l.apiErrorGone,
        (409, 'username_taken') => l.apiErrorUsernameTaken,
        (409, 'not_enough_points') => l.apiErrorNotEnoughPoints,
        (409, 'voucher_used') => l.apiErrorVoucherUsed,
        (409, 'voucher_expired') => l.apiErrorVoucherExpired,
        (409, 'poi_exists') => l.apiErrorPoiExists,
        (409, _) => l.apiErrorConflict,
        (413, 'audio_too_large') => l.apiErrorAudioTooLarge,
        (413, _) || (_, 'photo_too_large') => l.apiErrorPhotoTooLarge,
        (415, _) => l.apiErrorPhotoFormat,
        (422, 'no_speech') => l.apiErrorNoSpeech,
        (422, 'cannot_vote_own_report') => l.apiErrorOwnReport,
        (422, 'too_many_photos') => l.apiErrorTooManyPhotos,
        (422, 'action_is_automatic') => l.apiErrorAutomatic,
        (422, 'invalid_qr') => l.apiErrorInvalidQr,
        (422, 'qr_required') => l.apiErrorQrRequired,
        (422, 'neighborhood_required') => l.apiErrorNeighborhood,
        (422, 'cannot_follow_yourself') => l.apiErrorFollowYourself,
        (422, 'username_required') => l.apiErrorUsernameRequired,
        (422, 'location_outside_lleida') => l.apiErrorOutsideLleida,
        (422, _) => l.apiErrorInvalid,
        (429, 'daily_limit_reached') => l.apiErrorDailyLimit,
        (429, 'place_used_recently') => l.apiErrorPlaceRecent,
        (429, _) => l.apiErrorTooManyTries,
        (503, 'transcription_unavailable') => l.apiErrorDictationUnavailable,
        (502, 'transcription_failed') => l.apiErrorTranscriptionFailed,
        (503, 'auth_unavailable') => l.apiErrorAuthDown,
        _ => l.apiErrorServer(statusCode),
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

  Future<Map<String, String>> _headers({bool json = false, bool withToken = true}) async {
    final token = withToken ? await _token?.call() : null;
    return {
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
      // Els túnels públics de VS Code mostren un avís als navegadors si no.
      if (base.host.endsWith('devtunnels.ms')) 'X-Tunnel-Skip-AntiPhishing-Page': 'true',
    };
  }

  /// Si el token no val (caducat, d'una altra API o un inici de sessió que ha
  /// fallat), el backend respon 401 fins i tot a les lectures públiques. Llavors
  /// es torna a llegir com a convidat: així el mapa i el feed no es queden buits.
  /// Les rutes que demanen sessió (p. ex. `/me`) tornen a donar 401.
  Future<dynamic> get(String path, {Map<String, String>? query}) async {
    final token = await _token?.call();
    try {
      return await _send(() async => _http.get(_uri(path, query), headers: await _headers()));
    } on ApiException catch (e) {
      if (!e.isUnauthorized || token == null) rethrow;
      return _send(() async => _http.get(_uri(path, query), headers: await _headers(withToken: false)));
    }
  }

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
