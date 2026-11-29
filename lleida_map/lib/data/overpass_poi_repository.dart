import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/poi.dart';
import 'chain_shops.dart';
import 'poi_repository.dart';

/// Contenidors, parades de bus i comerç local de Lleida des d'OpenStreetMap.
///
/// Per carregar ràpid (Overpass pot trigar molt quan va saturat):
/// 1. Si hi ha dades desades al dispositiu, es mostren a l'instant. Si tenen
///    més de [maxAge], es descarreguen de nou en segon pla per a la propera
///    vegada que s'obri l'app.
/// 2. Si no n'hi ha (primera vegada), es fa servir la còpia que porta l'app
///    ([snapshotAsset]) i també s'actualitza en segon pla.
/// 3. Només si tampoc hi ha còpia, s'espera la descàrrega.
class OverpassPoiRepository implements PoiRepository {
  OverpassPoiRepository({
    http.Client? client,
    this.maxAge = const Duration(hours: 12),
    Future<String?> Function()? loadSnapshot,
    DateTime Function()? now,
  })  : _client = client ?? http.Client(),
        _loadSnapshot = loadSnapshot ?? _loadBundledSnapshot,
        _now = now ?? DateTime.now;

  final http.Client _client;
  final Duration maxAge;
  final Future<String?> Function() _loadSnapshot;
  final DateTime Function() _now;
  List<Poi>? _memory;

  /// Última actualització en segon pla (per als tests).
  Future<void>? backgroundRefresh;

  static const cacheKey = 'osm_pois_cache_v1';
  static const snapshotAsset = 'assets/osm_pois_snapshot.json';

  // Bounding box aproximado del municipio de Lleida (sur, oeste, norte, este).
  // Algo más amplio que el casco urbano para incluir barrios periféricos.
  static const _bbox = '41.570,0.560,41.665,0.700';

  static const _endpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  // Botigues de tot Lleida: sense locals buits ni cadenes (les que OSM
  // etiqueta amb marca), per mostrar només el comerç local.
  // tool/update_osm_snapshot.py llegeix aquesta consulta d'aquí: si la canvies,
  // regenera la còpia de l'app.
  static const _query = '''
[out:json][timeout:90];
(
  nwr["shop"]["shop"!="vacant"][!"brand"][!"brand:wikidata"]($_bbox);
  nwr["amenity"="recycling"]($_bbox);
  nwr["amenity"="waste_disposal"]($_bbox);
  node["highway"="bus_stop"]($_bbox);
  node["public_transport"="platform"]["bus"="yes"]($_bbox);
);
out center tags;
''';

  /// Etiquetes que fa servir l'app; la resta no es desa (menys espai).
  static const _keepTags = {
    'name', 'shop', 'amenity', 'recycling_type', 'highway', 'bus', 'public_transport',
    'route_ref', 'operator', 'opening_hours', 'website', 'phone',
  };

  @override
  Future<List<Poi>> fetchAll() async {
    if (_memory != null) return _memory!;

    final cached = await _readCache();
    if (cached != null) {
      if (_now().difference(cached.fetchedAt) > maxAge) _refreshInBackground();
      return _memory = _parse(cached.elements);
    }

    final snapshot = await _readSnapshot();
    if (snapshot != null) {
      _refreshInBackground();
      return _memory = _parse(snapshot);
    }

    return _memory = _parse(await _download());
  }

  void _refreshInBackground() {
    backgroundRefresh = _download().then((_) {}, onError: (_) {});
  }

  /// Descarrega d'Overpass i desa el resultat compactat al dispositiu.
  Future<List> _download() async {
    Object? lastError;
    for (final url in _endpoints) {
      try {
        final res = await _client
            .post(Uri.parse(url), body: {'data': _query})
            .timeout(const Duration(seconds: 90));
        if (res.statusCode != 200) {
          lastError = 'HTTP ${res.statusCode}';
          continue;
        }
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        final elements = [for (final e in data['elements'] as List) compact(e as Map)];
        await _writeCache(elements);
        return elements;
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('No se pudo cargar OSM: $lastError');
  }

  /// Element d'Overpass reduït: posició resolta i només les etiquetes útils.
  static Map<String, dynamic> compact(Map e) {
    final center = e['center'] as Map?;
    final tags = (e['tags'] as Map?) ?? const {};
    return {
      'type': e['type'],
      'id': e['id'],
      'lat': e['lat'] ?? center?['lat'],
      'lon': e['lon'] ?? center?['lon'],
      'tags': {
        for (final MapEntry(:key, :value) in tags.entries)
          if (_keepTags.contains(key) || '$key'.startsWith('recycling:')) '$key': '$value',
      },
    };
  }

  Future<({DateTime fetchedAt, List elements})?> _readCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(cacheKey);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return (
        fetchedAt: DateTime.parse(j['fetched_at'] as String),
        elements: j['elements'] as List,
      );
    } catch (_) {
      return null; // memòria cau corrupta o d'un format antic: es torna a baixar
    }
  }

  Future<void> _writeCache(List elements) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        cacheKey,
        jsonEncode({'fetched_at': _now().toUtc().toIso8601String(), 'elements': elements}),
      );
    } catch (_) {
      // Sense espai o sense permís: l'app funciona igual, només més lenta.
    }
  }

  Future<List?> _readSnapshot() async {
    try {
      final raw = await _loadSnapshot();
      if (raw == null) return null;
      return (jsonDecode(raw) as Map<String, dynamic>)['elements'] as List;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> _loadBundledSnapshot() => rootBundle.loadString(snapshotAsset);

  List<Poi> _parse(List elements) {
    final seen = <String>{};
    final result = <Poi>[];
    for (final e in elements.cast<Map<String, dynamic>>()) {
      // Nodos y áreas pueden compartir número de id en OSM: incluir el tipo.
      final id = 'osm-${e['type']}-${e['id']}';
      if (!seen.add(id)) continue; // una parada puede salir en 2 consultas
      // Los nodos traen lat/lon; las áreas (way/relation) traen su centro.
      final center = e['center'] as Map?;
      final lat = (e['lat'] ?? center?['lat']) as num?;
      final lon = (e['lon'] ?? center?['lon']) as num?;
      if (lat == null || lon == null) continue;
      final tags = Map<String, String>.from(
          (e['tags'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? {});
      // Cadenes sense etiqueta de marca: tampoc són comerç local.
      if (tags['shop'] != null && isChainShop(tags['name'])) continue;
      result.add(Poi(
        id: id,
        layer: Poi.layerFromTags(tags),
        position: LatLng(lat.toDouble(), lon.toDouble()),
        name: tags['name'],
        tags: tags,
      ));
    }
    return result;
  }

  @override
  Future<void> add(Poi poi) =>
      throw UnsupportedError('OpenStreetMap és només de lectura des de l\'app');
}
