import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Tipos de capa que se pueden activar/desactivar en el mapa.
enum PoiLayer {
  busStop('Parades bus', Icons.directions_bus, Color(0xFFD32F2F)),
  envasos('Envasos', Icons.delete, Color(0xFFFBC02D)), // groc
  paper('Paper', Icons.delete, Color(0xFF1976D2)), // blau
  vidre('Vidre', Icons.delete, Color(0xFF388E3C)), // verd
  organica('Orgànica', Icons.delete, Color(0xFF6D4C41)), // marró
  rebuig('Rebuig', Icons.delete, Color(0xFF616161)), // gris
  altres('Altres', Icons.recycling, Color(0xFF00897B));

  const PoiLayer(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  bool get isContainer => this != PoiLayer.busStop;
}

/// Punto de interés del mapa (contenedor o parada).
/// Independiente de la fuente: OSM ahora, backend (TigerData) después.
class Poi {
  const Poi({
    required this.id,
    required this.layer,
    required this.position,
    this.name,
    this.tags = const {},
  });

  final String id;
  final PoiLayer layer;
  final LatLng position;
  final String? name;
  final Map<String, String> tags;

  String get title => name ?? layer.label;

  Map<String, dynamic> toJson() => {
        'id': id,
        'layer': layer.name,
        'lat': position.latitude,
        'lon': position.longitude,
        'name': name,
        'tags': tags,
      };

  factory Poi.fromJson(Map<String, dynamic> j) => Poi(
        id: j['id'] as String,
        layer: PoiLayer.values.byName(j['layer'] as String),
        position: LatLng((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble()),
        name: j['name'] as String?,
        tags: Map<String, String>.from(j['tags'] as Map? ?? {}),
      );
}
