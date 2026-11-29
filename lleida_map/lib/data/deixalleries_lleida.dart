import 'package:latlong2/latlong.dart';

import '../models/opening_hours.dart';
import '../models/poi.dart';

/// Deixalleries fixes de Lleida amb l'horari oficial.
///
/// Fonts (consultades el 28/11/2026):
/// - Horaris i adreces: Ajuntament de Lleida, directori de paeria.cat i
///   urbanisme.paeria.cat/sostenibilitat (minideixalleries). La Generalitat
///   (Equipaments de Catalunya) dona els mateixos horaris.
/// - Coordenades: Generalitat de Catalunya, "Equipaments de Catalunya"
///   (camps UTM; els de latitud/longitud del dataset són erronis).
/// Les fitxes oficials no tenen data d'actualització: cal revisar-les de
/// tant en tant. Telèfon d'informació: 900 102 042.
class OfficialDeixalleria {
  const OfficialDeixalleria({
    required this.id,
    required this.name,
    required this.address,
    required this.position,
    required this.hours,
    required this.hoursText,
  });

  final String id;
  final String name;
  final String address;
  final LatLng position;
  final OpeningHours hours;

  /// Horari tal com el publica l'Ajuntament.
  final String hoursText;

  static const phone = '900 102 042';
  static const source = 'Ajuntament de Lleida';

  Poi toPoi() => Poi(
        id: id,
        layer: PoiLayer.deixalleria,
        position: position,
        name: name,
        tags: {
          'amenity': 'recycling',
          'recycling_type': 'centre',
          'name': name,
          'addr:full': address,
          'phone': phone,
          'opening_hours': hoursText,
          'source': source,
        },
      );
}

final deixalleriesLleida = <OfficialDeixalleria>[
  OfficialDeixalleria(
    id: 'paeria-deixalleria-pardinyes',
    name: 'Deixalleria de Pardinyes',
    address: 'Ctra. de Corbins, km 1 (darrere d\'ILNET)',
    position: const LatLng(41.62930, 0.63852),
    hoursText: 'De dilluns a dissabte de 9 a 20 h. Diumenges i festius de 9 a 14 h.',
    hours: OpeningHours({
      for (final d in [1, 2, 3, 4, 5, 6]) d: [TimeRange.hours(9, 20)],
      DateTime.sunday: [TimeRange.hours(9, 14)],
    }),
  ),
  OfficialDeixalleria(
    id: 'paeria-minideixalleria-estacio',
    name: 'Minideixalleria de l\'Estació',
    address: 'C/ del Nord, 37',
    position: const LatLng(41.61788, 0.63439),
    hoursText: 'De dilluns a dissabte de 15 a 21 h. Diumenges i festius de 10 a 14 h.',
    hours: OpeningHours({
      for (final d in [1, 2, 3, 4, 5, 6]) d: [TimeRange.hours(15, 21)],
      DateTime.sunday: [TimeRange.hours(10, 14)],
    }),
  ),
  OfficialDeixalleria(
    id: 'paeria-minideixalleria-mariola',
    name: 'Minideixalleria de la Mariola',
    address: 'C/ Germans Izquierdo, 3',
    position: const LatLng(41.61256, 0.61246),
    hoursText: 'Dilluns de 9 a 20 h.',
    hours: OpeningHours({DateTime.monday: [TimeRange.hours(9, 20)]}),
  ),
  OfficialDeixalleria(
    id: 'paeria-minideixalleria-bordeta',
    name: 'Minideixalleria de la Bordeta',
    address: 'C/ de les Roses, 49',
    position: const LatLng(41.60438, 0.64040),
    hoursText: 'Dilluns de 9 a 20 h.',
    hours: OpeningHours({DateTime.monday: [TimeRange.hours(9, 20)]}),
  ),
];

/// Horari estructurat d'una deixalleria oficial, per mostrar "Obert ara".
OpeningHours? officialHoursFor(String poiId) {
  for (final d in deixalleriesLleida) {
    if (d.id == poiId) return d.hours;
  }
  return null;
}
