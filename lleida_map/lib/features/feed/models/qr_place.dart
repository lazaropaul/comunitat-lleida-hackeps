import 'package:latlong2/latlong.dart';

import 'civic_action.dart';

/// Lloc amb QR que verifica una acció: una parada de bus o un comerç del barri.
///
/// Format del codi: `lleida:bus:<id>:<nom>` o `lleida:comerc:<id>:<nom>`.
/// Exemple: `lleida:bus:L3-12:Parada Rambla Ferran`.
///
/// El QR no porta la ubicació: la sap el servidor a partir de l'id (aquí,
/// [QrPlace.registry]). Així una foto del codi no serveix des de casa.
class QrPlace {
  const QrPlace({required this.action, required this.id, required this.name, this.location});

  final CivicActionType action;
  final String id;
  final String name;

  /// On està enganxat el QR. Null si el lloc no és al registre.
  final LatLng? location;

  /// Clau única per recordar quan s'ha validat.
  String get key => '${action.name}:$id';

  static QrPlace? parse(String? raw) {
    if (raw == null) return null;
    final parts = raw.trim().split(':');
    if (parts.length < 3 || parts[0] != 'lleida') return null;
    final action = switch (parts[1]) {
      'bus' => CivicActionType.publicTransport,
      'comerc' => CivicActionType.localShop,
      _ => null,
    };
    if (action == null || parts[2].isEmpty) return null;
    final id = parts[2];
    final name = parts.length > 3 ? parts.sublist(3).join(':') : id;
    return QrPlace(action: action, id: id, name: name, location: registry['${parts[1]}:$id']);
  }

  /// Codi d'un val de premi (`lleida:val:<codi>`): l'escaneja el comerç, no el veí.
  static String? voucherCode(String? raw) {
    final parts = raw?.trim().split(':') ?? const [];
    return parts.length == 3 && parts[0] == 'lleida' && parts[1] == 'val' ? parts[2] : null;
  }

  /// Ubicació de cada QR repartit (demo). Al backend serà una taula.
  static const registry = {
    'bus:L3-12': LatLng(41.6146, 0.6205), // Rambla Ferran
    'bus:L1-04': LatLng(41.6176, 0.6215), // Pl. Ricard Viñes
    'bus:L2-07': LatLng(41.6083, 0.6318), // Av. de Prat de la Riba
    'comerc:fleca-cappont': LatLng(41.6080, 0.6330),
    'comerc:mercat-pla': LatLng(41.6185, 0.6268),
  };

  /// Codis d'exemple per a la demo (i per imprimir-los).
  static const demoBus = 'lleida:bus:L3-12:Parada Rambla Ferran';
  static const demoShop = 'lleida:comerc:fleca-cappont:Fleca Cappont';
}
