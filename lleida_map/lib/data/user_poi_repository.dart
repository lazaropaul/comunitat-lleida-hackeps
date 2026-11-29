import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/poi.dart';
import 'poi_repository.dart';

/// Contenedores añadidos por los usuarios, guardados en el propio dispositivo.
/// Provisional: cuando exista el backend, estos puntos se enviarán allí y
/// los verán todos los usuarios.
class LocalUserPoiStore {
  static const _key = 'user_pois';

  Future<List<Poi>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const <String>[];
    return [for (final s in raw) Poi.fromJson(jsonDecode(s) as Map<String, dynamic>)];
  }

  Future<void> add(Poi poi) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const <String>[];
    await prefs.setStringList(_key, [...raw, jsonEncode(poi.toJson())]);
  }
}

/// Une una fuente de solo lectura (OSM), datos oficiales fijos y los puntos
/// de los usuarios.
class CombinedPoiRepository implements PoiRepository {
  CombinedPoiRepository({required this.base, required this.userStore, this.official = const []});

  final PoiRepository base;
  final LocalUserPoiStore userStore;

  /// Puntos oficiales (p. ej. deixalleries del Ayuntamiento). Sustituyen a
  /// los de OSM de la misma capa que estén a menos de [officialMergeRadiusMeters].
  final List<Poi> official;

  static const officialMergeRadiusMeters = 200.0;
  static const _distance = Distance();

  @override
  Future<List<Poi>> fetchAll() async {
    final [fromBase, fromUsers] = await Future.wait([base.fetchAll(), userStore.load()]);
    final kept = fromBase.where((p) => !official.any((o) =>
        o.layer == p.layer && _distance(o.position, p.position) <= officialMergeRadiusMeters));
    return [...kept, ...official, ...fromUsers];
  }

  @override
  Future<void> add(Poi poi) => userStore.add(poi);
}
