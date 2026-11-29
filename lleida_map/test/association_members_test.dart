import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/data/association_members.dart';
import 'package:lleida_civic/models/poi.dart';

Poi _shop(String id, String? name) => Poi(
      id: id,
      layer: PoiLayer.botigaRoba,
      position: const LatLng(41.61, 0.62),
      name: name,
      tags: {'shop': 'clothes', if (name != null) 'name': name},
    );

void main() {
  // Dades de prova (no són socis reals).
  final directory = AssociationDirectory.fromJson({
    'associations': [
      {
        'id': 'prova',
        'name': 'Associació de Prova',
        'members': [
          {'name': 'Botiga Amb Id', 'osm_id': 'osm-node-1'},
          {'name': 'Mercè Moda'},
        ],
      },
    ],
  });

  test('members are matched by OSM id or by normalised name', () {
    expect(directory.associationFor(_shop('osm-node-1', 'Un altre nom'))?.name, 'Associació de Prova');
    expect(directory.associationFor(_shop('osm-node-2', 'MERCE moda'))?.id, 'prova');
    expect(directory.associationFor(_shop('osm-node-3', 'Botiga qualsevol')), isNull);
    expect(directory.associationFor(_shop('osm-node-4', null)), isNull);
  });

  test('only shops can be members', () {
    const container = Poi(
      id: 'osm-node-1',
      layer: PoiLayer.vidre,
      position: LatLng(41.6, 0.6),
      name: 'Mercè Moda',
    );
    expect(directory.associationFor(container), isNull);
  });

  test('missing or broken data gives an empty directory', () async {
    expect((await AssociationDirectory.load(loader: () async => '{trencat')).isEmpty, isTrue);
    expect((await AssociationDirectory.load(loader: () => throw Exception('no hi és'))).isEmpty,
        isTrue);
  });

  test('the bundled file is valid and has no invented members', () async {
    final raw = File('assets/associacions_socis.json').readAsStringSync();
    final d = AssociationDirectory.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    expect(d.isEmpty, isTrue); // es farà servir quan les associacions donin les llistes
  });
}
