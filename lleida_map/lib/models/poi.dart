import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Tipos de capa que se pueden activar/desactivar en el mapa.
enum PoiLayer {
  busStop('Parades bus', Icons.directions_bus, Color(0xFFD32F2F)),
  // Comerç local (botigues independents, sense cadenes).
  botigaAlimentacio('Alimentació', Icons.local_grocery_store, Color(0xFF689F38)),
  botigaRoba('Roba i complements', Icons.checkroom, Color(0xFF8E24AA)),
  botigaElectro('Electrodomèstics i electrònica', Icons.devices_other, Color(0xFF0097A7)),
  botigaBellesa('Bellesa', Icons.spa, Color(0xFFEC407A)),
  botigaAltres('Altres botigues', Icons.storefront, Color(0xFF3949AB)),
  envasos('Envasos', Icons.delete, Color(0xFFFBC02D)), // groc
  paper('Paper', Icons.delete, Color(0xFF1976D2)), // blau
  vidre('Vidre', Icons.delete, Color(0xFF388E3C)), // verd
  organica('Orgànica', Icons.delete, Color(0xFF6D4C41)), // marró
  rebuig('Rebuig', Icons.delete, Color(0xFF616161)), // gris
  illa('Illa de contenidors', Icons.recycling, Color(0xFF00897B)), // diverses fraccions
  deixalleria('Deixalleria', Icons.warehouse, Color(0xFF7B1FA2)),
  deixalleriaMobil('Deixalleria mòbil', Icons.local_shipping, Color(0xFFC2185B)),
  altres('Altres', Icons.recycling, Color(0xFF455A64));

  const PoiLayer(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;

  bool get isShop => name.startsWith('botiga');
  bool get isContainer => this != PoiLayer.busStop && !isShop;

  static const _shopGroups = {
    botigaAlimentacio: [
      'supermarket', 'convenience', 'bakery', 'pastry', 'confectionery', 'butcher',
      'greengrocer', 'deli', 'seafood', 'cheese', 'wine', 'alcohol', 'beverages', 'coffee',
      'tea', 'frozen_food', 'chocolate', 'dairy', 'farm', 'health_food', 'food', 'spices',
      'nuts', 'pasta', 'water', 'organic',
    ],
    botigaRoba: [
      'clothes', 'shoes', 'fashion_accessories', 'bag', 'boutique', 'leather', 'tailor',
      'jewelry', 'watches',
    ],
    botigaElectro: [
      'appliance', 'electronics', 'mobile_phone', 'computer', 'hifi', 'electrical',
      'telecommunication', 'camera', 'video_games',
    ],
    botigaBellesa: [
      'beauty', 'hairdresser', 'cosmetics', 'perfumery', 'massage', 'chemist',
      'hairdresser_supply',
    ],
  };

  /// Capa d'una botiga segons l'etiqueta shop=* d'OSM.
  static PoiLayer forShop(String shop) {
    for (final MapEntry(key: layer, value: types) in _shopGroups.entries) {
      if (types.contains(shop)) return layer;
    }
    return botigaAltres;
  }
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

  /// Tipo de comercio en catalán, a partir de la etiqueta shop=* de OSM.
  String? get shopType {
    final s = tags['shop'];
    if (s == null) return null;
    return _shopTypes[s] ?? 'Botiga';
  }

  static const _shopTypes = {
    'clothes': 'Roba',
    'shoes': 'Calçat',
    'jewelry': 'Joieria',
    'watches': 'Rellotgeria',
    'beauty': 'Centre d\'estètica',
    'hairdresser': 'Perruqueria',
    'perfumery': 'Perfumeria',
    'cosmetics': 'Cosmètica',
    'optician': 'Òptica',
    'gift': 'Regals',
    'houseware': 'Parament de la llar',
    'interior_decoration': 'Decoració',
    'furniture': 'Mobles',
    'bed': 'Descans i matalassos',
    'mobile_phone': 'Telefonia mòbil',
    'telecommunication': 'Telefonia',
    'electronics': 'Electrònica',
    'computer': 'Informàtica',
    'travel_agency': 'Agència de viatges',
    'bag': 'Bosses i marroquineria',
    'fashion_accessories': 'Complements',
    'lottery': 'Loteria',
    'tobacco': 'Estanc',
    'supermarket': 'Supermercat',
    'convenience': 'Botiga de queviures',
    'bakery': 'Forn de pa',
    'pastry': 'Pastisseria',
    'confectionery': 'Confiteria',
    'butcher': 'Carnisseria',
    'deli': 'Delicatessen',
    'wine': 'Vins',
    'toys': 'Joguines',
    'books': 'Llibreria',
    'stationery': 'Papereria',
    'chemist': 'Drogueria',
    'florist': 'Floristeria',
    'photo': 'Fotografia',
    'music': 'Música',
    'sports': 'Esports',
    'greengrocer': 'Fruiteria',
    'seafood': 'Peixateria',
    'cheese': 'Formatgeria',
    'alcohol': 'Begudes',
    'beverages': 'Begudes',
    'coffee': 'Cafè',
    'tea': 'Te',
    'chocolate': 'Xocolateria',
    'frozen_food': 'Congelats',
    'dairy': 'Lleteria',
    'farm': 'Productes de la terra',
    'health_food': 'Dietètica',
    'food': 'Alimentació',
    'nuts': 'Fruits secs',
    'spices': 'Espècies',
    'organic': 'Productes ecològics',
    'boutique': 'Boutique',
    'leather': 'Pell',
    'tailor': 'Sastreria',
    'appliance': 'Electrodomèstics',
    'hifi': 'So i imatge',
    'electrical': 'Material elèctric',
    'camera': 'Fotografia',
    'video_games': 'Videojocs',
    'massage': 'Massatges',
    'hairdresser_supply': 'Productes de perruqueria',
    'hardware': 'Ferreteria',
    'variety_store': 'Basar',
    'car_repair': 'Taller mecànic',
    'car': 'Concessionari',
    'copyshop': 'Copisteria',
    'paint': 'Pintures',
    'pet': 'Animals',
    'garden_centre': 'Jardineria',
    'bicycle': 'Bicicletes',
    'second_hand': 'Segona mà',
  };

  /// Añadido por un ciudadano desde la app (pendiente de validación).
  bool get isUserAdded => tags['source'] == 'user';

  /// Fracciones que acepta este punto. Usa las etiquetas recycling:* de OSM y,
  /// si no hay, la propia capa (p. ej. un waste_disposal → rebuig).
  List<PoiLayer> get fractions {
    final f = fractionsFromTags(tags);
    return f.isEmpty && _fractionTags.containsKey(layer) ? [layer] : f;
  }

  static const _fractionTags = {
    PoiLayer.vidre: ['glass_bottles', 'glass'],
    PoiLayer.paper: ['paper', 'cardboard'],
    PoiLayer.envasos: ['plastic_packaging', 'plastic_bottles', 'plastic', 'cans', 'beverage_cartons'],
    PoiLayer.organica: ['organic', 'food_waste'],
    PoiLayer.rebuig: ['waste'],
  };

  static List<PoiLayer> fractionsFromTags(Map<String, String> tags) => [
        for (final MapEntry(key: layer, value: keys) in _fractionTags.entries)
          if (keys.any((k) => tags['recycling:$k'] == 'yes')) layer,
      ];

  /// Etiquetas OSM equivalentes a un contenedor que acepta [fractions].
  static Map<String, String> tagsForFractions(Iterable<PoiLayer> fractions) => {
        for (final f in fractions)
          if (_fractionTags.containsKey(f)) 'recycling:${_fractionTags[f]!.first}': 'yes',
      };

  /// Capa del mapa según las etiquetas (mismo criterio para OSM y usuarios).
  static PoiLayer layerFromTags(Map<String, String> t) {
    if (t['highway'] == 'bus_stop' || t['bus'] == 'yes') return PoiLayer.busStop;
    if (t['shop'] case final shop?) return PoiLayer.forShop(shop);
    if (t['recycling_type'] == 'centre') return PoiLayer.deixalleria;
    if (t['amenity'] == 'waste_disposal') return PoiLayer.rebuig;
    final fractions = fractionsFromTags(t);
    if (fractions.length > 1) return PoiLayer.illa;
    if (fractions.length == 1) return fractions.single;
    return PoiLayer.altres;
  }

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
