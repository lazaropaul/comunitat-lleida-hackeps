import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';

import '../models/incident.dart';
import 'incident_repository.dart';

/// Incidencias de ejemplo de otros usuarios ("demo-…"), para poder probar
/// "Sí, ho he vist" mientras no hay backend. Solo se cargan en modo debug y
/// se muestran con la etiqueta "Exemple".
///
/// Los poiId son contenedores y paradas reales de OSM del centro de Lleida.
class DemoIncidents {
  // v2: los ejemplos incluyen votos en contra. Al pasar de v1 a v2 se
  // recargan una vez (se pierden los votos dados a los ejemplos antiguos).
  static const _seededKey = 'demo_incidents_seeded_v2';

  static List<Incident> build(DateTime now) {
    Incident inc(
      String n,
      IncidentType type,
      double lat,
      double lon,
      String author,
      String description,
      Duration ago, {
      String? poiId,
      List<String> supporters = const [],
      List<String> rejecters = const [],
    }) =>
        Incident(
          id: 'demo-inc-$n',
          type: type,
          position: LatLng(lat, lon),
          createdAt: now.subtract(ago),
          poiId: poiId,
          description: description,
          authorId: author,
          supporters: supporters,
          rejecters: rejecters,
        );

    const a = 'demo-veina-1', b = 'demo-veina-2', c = 'demo-veina-3';
    return [
      // Contenedores
      inc('1', IncidentType.contenidorPle, 41.6160638, 0.6225362, a,
          'Desborda des de diumenge, hi ha bosses a terra.', const Duration(days: 2),
          poiId: 'osm-node-14201173412', supporters: [b, c]),
      inc('2', IncidentType.residusFora, 41.6150191, 0.6212508, b,
          'Han deixat un matalàs al costat dels contenidors.', const Duration(days: 1),
          poiId: 'osm-node-13314535888', supporters: [a]),
      inc('3', IncidentType.contenidorTrencat, 41.619069, 0.6233124, c,
          'La tapa del contenidor groc no tanca.', const Duration(hours: 5),
          poiId: 'osm-node-13300047087', rejecters: [b]),
      // Paradas de bus
      inc('4', IncidentType.paradaMalmesa, 41.6183196, 0.619586, a,
          'Vidre de la marquesina trencat.', const Duration(days: 3),
          poiId: 'osm-node-6149732248', supporters: [b, c]),
      inc('5', IncidentType.paradaSenseInfo, 41.6164279, 0.6207723, b,
          'La pantalla d\'horaris no funciona.', const Duration(hours: 20),
          poiId: 'osm-node-2128392799', supporters: [c], rejecters: [a]),
      // En la calle
      inc('6', IncidentType.calcada, 41.6170, 0.6188, c,
          'Forat gran al pas de vianants.', const Duration(days: 4), supporters: [a, b]),
      inc('7', IncidentType.enllumenat, 41.6188, 0.6215, a,
          'Fanal apagat fa una setmana.', const Duration(days: 6), rejecters: [b, c]),
      inc('8', IncidentType.abocament, 41.6157, 0.6196, b,
          'Runes abocades a la vorera.', const Duration(days: 1), supporters: [c]),
    ];
  }

  /// Carga los ejemplos la primera vez que se abre la app en debug.
  /// Si luego se quitan, no vuelven a aparecer solos.
  static Future<void> seedIfNeeded(IncidentRepository repo) async {
    // Amb el backend no: els exemples s'hi pujarien com a incidències reals.
    if (!kDebugMode || AppConfig.useApi) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seededKey) ?? false) return;
    await removeAll(repo); // sustituye los de versiones anteriores
    await seed(repo);
    await prefs.setBool(_seededKey, true);
  }

  /// Añade los ejemplos que falten (no duplica los que ya están).
  static Future<void> seed(IncidentRepository repo) async {
    final existing = {for (final i in await repo.fetchAll()) i.id};
    for (final i in build(DateTime.now())) {
      if (!existing.contains(i.id)) await repo.add(i);
    }
  }

  static Future<void> removeAll(IncidentRepository repo) async {
    for (final i in await repo.fetchAll()) {
      if (i.isDemo) await repo.delete(i.id);
    }
  }
}
