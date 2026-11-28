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
  // Algo más amplio que el casco urbano para incluir barrios periféricos.
  static const _bbox = '41.570,0.560,41.665,0.700';

  static const _endpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  static const _query = '''
[out:json][timeout:60];
(
  nwr["amenity"="recycling"]($_bbox);
  nwr["amenity"="waste_disposal"]($_bbox);
  node["highway"="bus_stop"]($_bbox);
  node["public_transport"="platform"]["bus"="yes"]($_bbox);
);
out center tags;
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
      result.add(Poi(
        id: id,
        layer: _layerFor(tags),
        position: LatLng(lat.toDouble(), lon.toDouble()),
        name: tags['name'],
        tags: tags,
      ));
    }
    return result;
  }

  static PoiLayer _layerFor(Map<String, String> t) {
    if (t['highway'] == 'bus_stop' || t['bus'] == 'yes') return PoiLayer.busStop;
    if (t['recycling_type'] == 'centre') return PoiLayer.deixalleria;
    if (t['amenity'] == 'waste_disposal') return PoiLayer.rebuig;
    final fractions = Poi.fractionsFromTags(t);
    if (fractions.length > 1) return PoiLayer.illa;
    if (fractions.length == 1) return fractions.single;
    return PoiLayer.altres;
  }
}
