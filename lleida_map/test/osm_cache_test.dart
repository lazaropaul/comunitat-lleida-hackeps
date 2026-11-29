import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lleida_civic/data/overpass_poi_repository.dart';
import 'package:lleida_civic/models/poi.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Resposta d'Overpass amb un contenidor de vidre i una botiga (àrea amb centre).
String _overpass(String shopName) => jsonEncode({
      'elements': [
        {
          'type': 'node',
          'id': 1,
          'lat': 41.61,
          'lon': 0.62,
          'tags': {'amenity': 'recycling', 'recycling:glass_bottles': 'yes', 'check_date': 'x'},
        },
        {
          'type': 'way',
          'id': 2,
          'center': {'lat': 41.62, 'lon': 0.63},
          'tags': {'shop': 'bakery', 'name': shopName, 'opening_hours': 'Mo-Sa 08:00-14:00'},
        },
      ],
    });

void main() {
  late int calls;
  late String serverShopName;
  late http.Client client;
  final t0 = DateTime(2026, 11, 29, 10);

  setUp(() {
    calls = 0;
    serverShopName = 'Forn Nou';
    client = MockClient((_) async {
      calls++;
      return http.Response(_overpass(serverShopName), 200);
    });
  });

  OverpassPoiRepository repo({DateTime? now, String? snapshot}) => OverpassPoiRepository(
        client: client,
        now: () => now ?? t0,
        loadSnapshot: () async => snapshot,
      );

  test('first run without cache or snapshot downloads and saves a compact cache', () async {
    SharedPreferences.setMockInitialValues({});
    final pois = await repo().fetchAll();
    expect(calls, 1);
    expect(pois.map((p) => p.layer), [PoiLayer.vidre, PoiLayer.botigaAlimentacio]);
    expect(pois.last.position.latitude, 41.62); // centre de l'àrea

    final saved = (await SharedPreferences.getInstance()).getString(OverpassPoiRepository.cacheKey)!;
    expect(saved, isNot(contains('check_date'))); // etiquetes inútils fora
    expect(saved, contains('opening_hours'));
  });

  test('a fresh cache is shown without any network call', () async {
    SharedPreferences.setMockInitialValues({});
    await repo().fetchAll(); // omple la memòria cau
    calls = 0;
    final pois = await repo(now: t0.add(const Duration(hours: 2))).fetchAll();
    expect(calls, 0);
    expect(pois, hasLength(2));
  });

  test('an old cache is shown at once and refreshed in the background', () async {
    SharedPreferences.setMockInitialValues({});
    await repo().fetchAll();
    calls = 0;
    serverShopName = 'Forn Renovat';

    final later = repo(now: t0.add(const Duration(days: 2)));
    final pois = await later.fetchAll();
    expect(pois.last.name, 'Forn Nou'); // de moment, el que hi havia
    await later.backgroundRefresh;
    expect(calls, 1);

    final next = await repo(now: t0.add(const Duration(days: 2, minutes: 1))).fetchAll();
    expect(next.last.name, 'Forn Renovat'); // la propera vegada, l'actualitzat
  });

  test('without cache the bundled snapshot is used and refreshed in the background', () async {
    SharedPreferences.setMockInitialValues({});
    final snapshot = jsonEncode({
      'fetched_at': '2026-11-01T00:00:00Z',
      'elements': [OverpassPoiRepository.compact(jsonDecode(_overpass('Forn de la còpia'))['elements'][1])],
    });
    final r = repo(snapshot: snapshot);
    final pois = await r.fetchAll();
    expect(pois.single.name, 'Forn de la còpia');
    await r.backgroundRefresh;
    expect(calls, 1);
  });

  test('a broken cache is ignored instead of crashing', () async {
    SharedPreferences.setMockInitialValues({OverpassPoiRepository.cacheKey: '{no és json'});
    final pois = await repo().fetchAll();
    expect(pois, hasLength(2));
    expect(calls, 1);
  });
}
