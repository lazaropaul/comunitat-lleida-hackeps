import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lleida_civic/data/chain_shops.dart';
import 'package:lleida_civic/data/overpass_poi_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('names are normalised before comparing', () {
    expect(normalizeShopName('Viatges El corte inglés'), 'viatges el corte ingles');
    expect(normalizeShopName('bonÀrea Cash & Carry'), 'bonarea cash carry');
    expect(normalizeShopName('K-tuin Apple Premium Reseller'), 'k tuin apple premium reseller');
  });

  test('foreign chains and big Spanish/Catalan companies are not local', () {
    for (final name in ['Afflelou', 'Zeeman', 'Viatges El corte inglés', 'Esclat', 'Rodi Motor Services']) {
      expect(isChainShop(name), isTrue, reason: name);
    }
  });

  test('local shops with similar names are kept', () {
    for (final name in ['Santiveri Joier', 'Cansaladeries Carner', 'Forn M. Serra', 'Federòptics Helin', null]) {
      expect(isChainShop(name), isFalse, reason: '$name');
    }
  });

  test('the repository drops chain shops but keeps everything else', () async {
    SharedPreferences.setMockInitialValues({});
    Map<String, dynamic> shop(int id, String name) =>
        {'type': 'node', 'id': id, 'lat': 41.61, 'lon': 0.62, 'tags': {'shop': 'clothes', 'name': name}};
    final body = jsonEncode({
      'elements': [
        shop(1, 'Macson'),
        shop(2, 'Boutique de la Mercè'),
        // Un contenidor amb un nom que coincideix no s'ha de tocar: no és botiga.
        {'type': 'node', 'id': 3, 'lat': 41.6, 'lon': 0.6, 'tags': {'amenity': 'recycling', 'name': 'Esclat'}},
      ],
    });
    final repo = OverpassPoiRepository(
      // Overpass respon en UTF-8 (hi ha accents: "Mercè").
      client: MockClient((_) async => http.Response.bytes(utf8.encode(body), 200)),
      loadSnapshot: () async => null,
    );
    final names = (await repo.fetchAll()).map((p) => p.name);
    expect(names, ['Boutique de la Mercè', 'Esclat']);
  });
}
