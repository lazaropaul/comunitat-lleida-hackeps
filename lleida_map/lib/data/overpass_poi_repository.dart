import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/poi.dart';
import 'poi_repository.dart';

/// Descarga contenedores y paradas de bus de Lleida desde OpenStreetMap.
class OverpassPoiRepository implements PoiRepository {
  OverpassPoiRepository({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  List<Poi>? _cache;

  // Bounding box aproximado del municipio de Lleida (sur, oeste, norte, este).
  static const _bbox = '41.585,0.575,41.650,0.675';

  static const _endpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  static const _query = '''
[out:json][timeout:30];
(
  node["amenity"="recycling"]($_bbox);
  node["amenity"="waste_disposal"]($_bbox);
  node["highway"="bus_stop"]($_bbox);
  node["public_transport"="platform"]["bus"="yes"]($_bbox);
);
out body;
''';

  @override
  Future<List<Poi>> fetchAll() async {
    if (_cache != null) return _cache!;
    Object? lastError;
    for (final url in _endpoints) {
      try {
        final res = await _client
            .post(Uri.parse(url), body: {'data': _query})
            .timeout(const Duration(seconds: 40));
        if (res.statusCode != 200) {
          lastError = 'HTTP ${res.statusCode}';
          continue;
        }
        final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
        return _cache = _parse(data['elements'] as List);
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('No se pudo cargar OSM: $lastError');
  }

  List<Poi> _parse(List elements) {
    final seen = <String>{};
    final result = <Poi>[];
    for (final e in elements.cast<Map<String, dynamic>>()) {
      final id = 'osm-${e['id']}';
      if (!seen.add(id)) continue; // una parada puede salir en 2 consultas
      final tags = Map<String, String>.from(
          (e['tags'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? {});
      result.add(Poi(
        id: id,
        layer: _layerFor(tags),
        position: LatLng((e['lat'] as num).toDouble(), (e['lon'] as num).toDouble()),
        name: tags['name'],
        tags: tags,
      ));
    }
    return result;
  }

  static PoiLayer _layerFor(Map<String, String> t) {
    if (t['highway'] == 'bus_stop' || t['bus'] == 'yes') return PoiLayer.busStop;
    if (t['amenity'] == 'waste_disposal') return PoiLayer.rebuig;
    bool has(String k) => t['recycling:$k'] == 'yes';
    if (has('glass_bottles') || has('glass')) return PoiLayer.vidre;
    if (has('paper') || has('cardboard')) return PoiLayer.paper;
    if (has('plastic_packaging') || has('cans') || has('plastic') || has('beverage_cartons')) {
      return PoiLayer.envasos;
    }
    if (has('organic') || has('food_waste')) return PoiLayer.organica;
    if (has('waste')) return PoiLayer.rebuig;
    return PoiLayer.altres;
  }
}
