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

  // Botigues de tot Lleida: sense locals buits ni cadenes (les que OSM
  // etiqueta amb marca), per mostrar només el comerç local.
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

  @override
  Future<List<Poi>> fetchAll() async {
    if (_cache != null) return _cache!;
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
