import 'dart:typed_data';

import 'package:http_parser/http_parser.dart' show MediaType;

import 'api_client.dart';

/// Dictat de veu: envia una nota de veu (WAV) al backend, que la passa a
/// Google Gemini i retorna el text. La clau de Gemini és al servidor, mai a
/// l'app. Cal sessió iniciada.
///
/// `POST /transcriptions` (multipart: `audio` i `language`) → `{"text": "…"}`.
class ApiTranscriber {
  ApiTranscriber(this._api);

  final ApiClient _api;

  /// [language]: l'idioma de l'app (ca, es o en), com a pista per a Gemini.
  Future<String> transcribe(Uint8List wav, {String language = 'ca'}) async {
    final body = await _api.upload(
      '/transcriptions',
      'audio',
      [(wav, 'nota-de-veu.wav')],
      fields: {'language': language},
      contentType: MediaType('audio', 'wav'),
    ) as Map<String, dynamic>;
    return (body['text'] as String).trim();
  }
}
