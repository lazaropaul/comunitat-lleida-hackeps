import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/civic_action.dart';
import '../models/qr_place.dart';

enum QrCheck { ok, wrongCode, voucher, tooFar, noLocation, alreadyUsed }

class QrVerification {
  const QrVerification(this.result, {this.place, this.distance, this.voucherCode});

  final QrCheck result;
  final QrPlace? place;

  /// Metres fins al QR, si s'ha pogut mesurar.
  final double? distance;
  final String? voucherCode;

  bool get ok => result == QrCheck.ok;
}

/// Comprova un QR abans de donar punts. Per evitar que una foto del codi
/// serveixi per sumar punts des de qualsevol lloc:
/// 1. cal ser a menys de [maxDistance] metres d'on està enganxat;
/// 2. el mateix lloc només compta un cop cada [cooldownFor].
class QrVerifier {
  QrVerifier({required this.locate, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  /// Posició actual de l'usuari (null si no hi ha permís o GPS).
  final Future<LatLng?> Function() locate;
  final DateTime Function() _clock;

  static const maxDistance = 150.0;
  static const _prefsKey = 'qr_last_use';

  static Duration cooldownFor(CivicActionType action) =>
      action == CivicActionType.publicTransport ? const Duration(hours: 2) : const Duration(hours: 20);

  /// [expected]: l'acció que s'està registrant, o null des del lector genèric.
  /// [simulatedAt]: posició simulada per a la demo (com si fossis al lloc).
  Future<QrVerification> check(String raw, {CivicActionType? expected, LatLng? simulatedAt}) async {
    final voucher = QrPlace.voucherCode(raw);
    if (voucher != null) return QrVerification(QrCheck.voucher, voucherCode: voucher);

    final place = QrPlace.parse(raw);
    // Un codi signat d'un lloc que el mòbil no té al registre el comprova el servidor.
    if (place == null || (place.location == null && !place.signed) || (expected != null && place.action != expected)) {
      return QrVerification(QrCheck.wrongCode, place: place);
    }

    final last = (await _uses())[place.key];
    if (last != null && _clock().difference(last) < cooldownFor(place.action)) {
      return QrVerification(QrCheck.alreadyUsed, place: place);
    }

    final target = place.location;
    double? distance;
    if (target != null) {
      final here = simulatedAt ?? await locate();
      if (here == null) return QrVerification(QrCheck.noLocation, place: place);
      distance = const Distance().as(LengthUnit.Meter, here, target);
      if (distance > maxDistance) return QrVerification(QrCheck.tooFar, place: place, distance: distance);
    }

    await _markUsed(place);
    return QrVerification(QrCheck.ok, place: place, distance: distance);
  }

  Future<Map<String, DateTime>> _uses() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, DateTime.parse(v as String)));
  }

  Future<void> _markUsed(QrPlace place) async {
    final uses = await _uses();
    uses[place.key] = _clock();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(uses.map((k, v) => MapEntry(k, v.toIso8601String()))));
  }
}
