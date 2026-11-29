import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/data/deixalleries_lleida.dart';
import 'package:lleida_civic/data/poi_repository.dart';
import 'package:lleida_civic/data/user_poi_repository.dart';
import 'package:lleida_civic/models/opening_hours.dart';
import 'package:lleida_civic/models/poi.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOsm implements PoiRepository {
  _FakeOsm(this.pois);
  final List<Poi> pois;
  @override
  Future<List<Poi>> fetchAll() async => pois;
  @override
  Future<void> add(Poi poi) => throw UnsupportedError('read-only');
}

OfficialDeixalleria _byId(String id) => deixalleriesLleida.firstWhere((d) => d.id == id);

void main() {
  // 30/11/2026 és dilluns.
  DateTime at(int day, int hour, [int minute = 0]) => DateTime(2026, 11, day, hour, minute);

  test('Pardinyes: open Mon–Sat 9–20 and Sunday 9–14', () {
    final h = _byId('paeria-deixalleria-pardinyes').hours;
    expect(h.isOpenAt(at(30, 9)), isTrue); // dilluns 9:00
    expect(h.isOpenAt(at(30, 19, 59)), isTrue);
    expect(h.isOpenAt(at(30, 20)), isFalse); // tanca a les 20:00
    expect(h.isOpenAt(at(29, 13)), isTrue); // diumenge 13:00
    expect(h.isOpenAt(at(29, 15)), isFalse); // diumenge 15:00
  });

  test('status text says when it closes or opens next', () {
    final pardinyes = _byId('paeria-deixalleria-pardinyes').hours;
    expect(pardinyes.statusAt(at(30, 10)), 'Obert ara · tanca a les 20:00');
    expect(pardinyes.statusAt(at(30, 7)), 'Tancat · obre avui a les 9:00');
    expect(pardinyes.statusAt(at(30, 21)), 'Tancat · obre demà a les 9:00');

    final mariola = _byId('paeria-minideixalleria-mariola').hours; // només dilluns
    expect(mariola.statusAt(at(30, 12)), 'Obert ara · tanca a les 20:00');
    expect(mariola.statusAt(at(30, 21)), 'Tancat · obre dilluns a les 9:00');
    expect(mariola.statusAt(DateTime(2026, 12, 6, 12)), 'Tancat · obre demà a les 9:00');
  });

  test('a schedule with no hours is always closed', () {
    expect(const OpeningHours({}).statusAt(at(30, 12)), 'Tancat');
  });

  test('official deixalleries replace nearby OSM ones of the same layer', () async {
    SharedPreferences.setMockInitialValues({});
    final official = _byId('paeria-deixalleria-pardinyes').toPoi();
    const osmNear = Poi(
      id: 'osm-way-1',
      layer: PoiLayer.deixalleria,
      position: LatLng(41.6298, 0.6390), // ~70 m
    );
    const osmFar = Poi(
      id: 'osm-way-2',
      layer: PoiLayer.deixalleria,
      position: LatLng(41.55, 0.60), // lluny: es manté
    );
    const glassNear = Poi(
      id: 'osm-node-3',
      layer: PoiLayer.vidre, // una altra capa: es manté
      position: LatLng(41.6293, 0.6386),
    );
    final repo = CombinedPoiRepository(
      base: _FakeOsm([osmNear, osmFar, glassNear]),
      userStore: LocalUserPoiStore(),
      official: [official],
    );
    final ids = (await repo.fetchAll()).map((p) => p.id);
    expect(ids, containsAll(['osm-way-2', 'osm-node-3', official.id]));
    expect(ids, isNot(contains('osm-way-1')));
  });

  test('every official deixalleria has hours, address and is in Lleida', () {
    for (final d in deixalleriesLleida) {
      final poi = d.toPoi();
      expect(poi.layer, PoiLayer.deixalleria);
      expect(poi.tags['opening_hours'], isNotEmpty);
      expect(poi.tags['addr:full'], isNotEmpty);
      expect(d.position.latitude, inInclusiveRange(41.57, 41.665));
      expect(d.position.longitude, inInclusiveRange(0.56, 0.70));
      expect(officialHoursFor(d.id), same(d.hours));
    }
  });
}
