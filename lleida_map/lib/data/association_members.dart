import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/poi.dart';
import 'chain_shops.dart' show normalizeShopName;

/// Comerços socis de les associacions de comerciants de Lleida.
///
/// Les dades són a [asset] i les ha de facilitar cada associació (amb el
/// seu permís). Cada soci es relaciona amb una botiga del mapa per:
/// - `osm_id` ("osm-node-123", el més fiable), o si no n'hi ha,
/// - `name`: el nom de la botiga, comparat sense majúscules ni accents.
class AssociationMember {
  const AssociationMember({required this.name, this.osmId});
  final String name;
  final String? osmId;
}

class Association {
  const Association({required this.id, required this.name, required this.members});
  final String id;
  final String name;
  final List<AssociationMember> members;
}

class AssociationDirectory {
  AssociationDirectory(this.associations) {
    for (final a in associations) {
      for (final m in a.members) {
        if (m.osmId != null) _byOsmId[m.osmId!] = a;
        _byName.putIfAbsent(normalizeShopName(m.name), () => a);
      }
    }
  }

  static final empty = AssociationDirectory(const []);
  static const asset = 'assets/associacions_socis.json';

  final List<Association> associations;
  final _byOsmId = <String, Association>{};
  final _byName = <String, Association>{};

  bool get isEmpty => associations.every((a) => a.members.isEmpty);

  /// Associació de la qual és soci aquest comerç, o null.
  Association? associationFor(Poi p) {
    if (!p.layer.isShop) return null;
    return _byOsmId[p.id] ?? (p.name == null ? null : _byName[normalizeShopName(p.name!)]);
  }

  factory AssociationDirectory.fromJson(Map<String, dynamic> j) => AssociationDirectory([
        for (final a in (j['associations'] as List? ?? const []).cast<Map<String, dynamic>>())
          Association(
            id: a['id'] as String,
            name: a['name'] as String,
            members: [
              for (final m in (a['members'] as List? ?? const []).cast<Map<String, dynamic>>())
                AssociationMember(name: m['name'] as String, osmId: m['osm_id'] as String?),
            ],
          ),
      ]);

  /// Carrega el fitxer de socis; si no hi és o està malament, queda buit.
  static Future<AssociationDirectory> load({Future<String> Function()? loader}) async {
    try {
      final raw = await (loader ?? () => rootBundle.loadString(asset))();
      return AssociationDirectory.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return empty;
    }
  }
}
