import '../../../core/config.dart';
import 'civic_action.dart';

/// Lloc amb QR que verifica una acció: una parada de bus o un comerç del barri.
///
/// Formats del codi:
/// - **Signat** (el del backend): `lleida:<kind>:<id>:<sig>`, amb `kind` `bus` o
///   `comerc` i `sig` els 16 primers caràcters hex d'un HMAC que només sap fer
///   el servidor. El nom no hi és: el torna el servidor en registrar l'acció.
///   Exemple: `lleida:bus:L3-12:3f9a0c41d2b7e865`.
/// - **Antic** (només la demo, sense backend): `lleida:<kind>:<id>:<nom>`.
///   Exemple: `lleida:bus:L3-12:Parada Rambla Ferran`. El servidor el rebutja.
class QrPlace {
  const QrPlace({required this.action, required this.id, required this.name, this.signature});

  /// El lloc que torna el servidor a `ActionResult.place` (`{id, kind, name}`).
  /// Null si el `kind` no és de cap acció que l'app conegui.
  static QrPlace? fromJson(Map<String, dynamic> json) {
    final action = _actionOf(json['kind'] as String?);
    if (action == null) return null;
    final id = '${json['id']}';
    final name = json['name'] as String?;
    return QrPlace(action: action, id: id, name: name == null || name.isEmpty ? id : name);
  }

  final CivicActionType action;
  final String id;

  /// El nom per mostrar. Amb un codi signat, fins que respon el servidor, és l'[id].
  final String name;

  /// La signatura dels codis signats (null als antics).
  final String? signature;

  bool get signed => signature != null;

  /// `bus` o `comerc`, com al codi i a l'API.
  String get kind => action == CivicActionType.publicTransport ? 'bus' : 'comerc';

  static final _sig = RegExp(r'^[0-9a-fA-F]{16}$');

  static CivicActionType? _actionOf(String? kind) => switch (kind) {
        'bus' => CivicActionType.publicTransport,
        'comerc' => CivicActionType.localShop,
        _ => null,
      };

  /// Llegeix un codi escanejat. Null si no és d'un lloc de Lleida.
  ///
  /// El format antic només s'accepta amb [allowLegacy], que per defecte és cert
  /// sense backend (`!AppConfig.useApi`): el servidor no l'acceptaria.
  static QrPlace? parse(String? raw, {bool? allowLegacy}) {
    if (raw == null) return null;
    final parts = raw.trim().split(':');
    if (parts.length < 3 || parts[0] != 'lleida') return null;
    final action = _actionOf(parts[1]);
    final id = parts[2].trim();
    if (action == null || id.isEmpty) return null;

    if (parts.length == 4 && _sig.hasMatch(parts[3])) {
      return QrPlace(action: action, id: id, name: id, signature: parts[3].toLowerCase());
    }
    if (!(allowLegacy ?? !AppConfig.useApi)) return null;
    final name = parts.length > 3 ? parts.sublist(3).join(':').trim() : id;
    return QrPlace(action: action, id: id, name: name.isEmpty ? id : name);
  }

  /// Codis d'exemple per a la demo sense backend (format antic, no signats).
  static const demoBus = 'lleida:bus:L3-12:Parada Rambla Ferran';
  static const demoShop = 'lleida:comerc:fleca-cappont:Fleca Cappont';
}
