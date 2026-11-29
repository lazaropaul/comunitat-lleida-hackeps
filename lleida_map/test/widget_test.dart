import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/data/user_poi_repository.dart';
import 'package:lleida_civic/models/poi.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  test('user-added container tags classify like OSM ones', () {
    final one = Poi.tagsForFractions({PoiLayer.vidre});
    expect(Poi.layerFromTags({'amenity': 'recycling', ...one}), PoiLayer.vidre);
    final many = Poi.tagsForFractions({PoiLayer.paper, PoiLayer.organica});
    expect(Poi.layerFromTags({'amenity': 'recycling', ...many}), PoiLayer.illa);
  });

  test('waste_disposal counts as a rebuig fraction for duplicate checks', () {
    const p = Poi(
      id: 'osm-node-2',
      layer: PoiLayer.rebuig,
      position: LatLng(41.6, 0.6),
      tags: {'amenity': 'waste_disposal'},
    );
    expect(p.fractions, [PoiLayer.rebuig]);
  });

  test('LocalUserPoiStore persists added containers', () async {
    SharedPreferences.setMockInitialValues({});
    final store = LocalUserPoiStore();
    final poi = Poi(
      id: 'user-1',
      layer: PoiLayer.paper,
      position: const LatLng(41.61, 0.62),
      tags: {'source': 'user', ...Poi.tagsForFractions({PoiLayer.paper})},
    );
    await store.add(poi);
    final loaded = await LocalUserPoiStore().load();
    expect(loaded.single.id, 'user-1');
    expect(loaded.single.isUserAdded, isTrue);
    expect(loaded.single.layer, PoiLayer.paper);
  });

  test('shops are split into categories and are never containers', () {
    expect(Poi.layerFromTags({'shop': 'bakery'}), PoiLayer.botigaAlimentacio);
    expect(Poi.layerFromTags({'shop': 'clothes'}), PoiLayer.botigaRoba);
    expect(Poi.layerFromTags({'shop': 'appliance'}), PoiLayer.botigaElectro);
    expect(Poi.layerFromTags({'shop': 'hairdresser'}), PoiLayer.botigaBellesa);
    expect(Poi.layerFromTags({'shop': 'hardware'}), PoiLayer.botigaAltres);
    for (final l in PoiLayer.values.where((l) => l.isShop)) {
      expect(l.isContainer, isFalse, reason: l.name);
    }
    expect(PoiLayer.vidre.isShop, isFalse);
    const shop = Poi(
      id: 'osm-node-9',
      layer: PoiLayer.botigaRoba,
      position: LatLng(41.616, 0.623),
      tags: {'shop': 'clothes'},
    );
    expect(shop.shopType, 'Roba');
    expect(shop.fractions, isEmpty);
    expect(const Poi(id: 'x', layer: PoiLayer.botigaAltres, position: LatLng(41.6, 0.6),
            tags: {'shop': 'something_rare'}).shopType, 'Botiga');
  });
}
