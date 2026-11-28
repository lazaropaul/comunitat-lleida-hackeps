import 'civic_action.dart';

/// Lloc amb QR que verifica una acció: una parada de bus o un comerç del barri.
///
/// Format del codi: `lleida:bus:<id>:<nom>` o `lleida:comerc:<id>:<nom>`.
/// Exemple: `lleida:bus:L3-12:Parada Rambla Ferran`.
class QrPlace {
  const QrPlace({required this.action, required this.id, required this.name});

  final CivicActionType action;
  final String id;
  final String name;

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
    final name = parts.length > 3 ? parts.sublist(3).join(':') : parts[2];
    return QrPlace(action: action, id: parts[2], name: name);
  }

  /// Codis d'exemple per a la demo (i per imprimir-los).
  static const demoBus = 'lleida:bus:L3-12:Parada Rambla Ferran';
  static const demoShop = 'lleida:comerc:fleca-cappont:Fleca Cappont';
}
