import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/models/poi.dart';

void main() {
  test('Poi survives a JSON round trip (backend contract)', () {
    const poi = Poi(
      id: 'osm-1',
      layer: PoiLayer.vidre,
      position: LatLng(41.6176, 0.62),
      name: 'Plaça Paeria',
      tags: {'amenity': 'recycling'},
    );
    final back = Poi.fromJson(poi.toJson());
    expect(back.id, poi.id);
    expect(back.layer, PoiLayer.vidre);
    expect(back.position, poi.position);
    expect(back.name, poi.name);
    expect(back.tags, poi.tags);
  });

  test('fractionsFromTags detects every fraction of a container island', () {
    final f = Poi.fractionsFromTags({
      'recycling:glass_bottles': 'yes',
      'recycling:paper': 'yes',
      'recycling:cans': 'yes',
      'recycling:organic': 'no',
    });
    expect(f, [PoiLayer.vidre, PoiLayer.paper, PoiLayer.envasos]);
  });
}
