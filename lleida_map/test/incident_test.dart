import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/data/demo_incidents.dart';
import 'package:lleida_civic/data/incident_repository.dart';
import 'package:lleida_civic/data/user_identity.dart';
import 'package:lleida_civic/models/incident.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final sample = Incident(
    id: 'inc-1',
    type: IncidentType.contenidorPle,
    position: const LatLng(41.6176, 0.62),
    createdAt: DateTime(2026, 11, 28, 17, 30),
    poiId: 'osm-node-123',
    description: 'Desborda des d\'ahir',
  );

  test('Incident survives a JSON round trip (backend contract)', () {
    final back = Incident.fromJson(sample.toJson());
    expect(back.id, sample.id);
    expect(back.type, IncidentType.contenidorPle);
    expect(back.position, sample.position);
    expect(back.createdAt, sample.createdAt);
    expect(back.poiId, sample.poiId);
    expect(back.description, sample.description);
    expect(back.isOpen, isTrue);
  });

  test('each target only offers types that make sense for it', () {
    final bus = IncidentType.forTarget(IncidentTarget.busStop);
    expect(bus, contains(IncidentType.paradaMalmesa));
    expect(bus, isNot(contains(IncidentType.contenidorPle)));
    expect(bus, isNot(contains(IncidentType.calcada)));

    final street = IncidentType.forTarget(IncidentTarget.street);
    expect(street, containsAll([IncidentType.calcada, IncidentType.abocament]));
    expect(street, isNot(contains(IncidentType.contenidorTrencat)));

    for (final t in IncidentTarget.values) {
      expect(IncidentType.forTarget(t), contains(IncidentType.altres));
    }
  });

  test('LocalIncidentRepository persists reported incidents', () async {
    SharedPreferences.setMockInitialValues({});
    await LocalIncidentRepository().add(sample);
    final loaded = await LocalIncidentRepository().fetchAll();
    expect(loaded.single.id, 'inc-1');
    expect(loaded.single.poiId, 'osm-node-123');
  });

  test('photo, author and supporters survive the JSON round trip', () {
    final withPhoto = Incident(
      id: 'inc-2',
      type: IncidentType.calcada,
      position: const LatLng(41.6, 0.6),
      createdAt: DateTime(2026, 11, 28),
      authorId: 'u-me',
      supporters: const ['u-a', 'u-b'],
      rejecters: const ['u-c'],
      photo: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0x00, 0x42]),
    );
    final back = Incident.fromJson(withPhoto.toJson());
    expect(back.authorId, 'u-me');
    expect(back.supporters, ['u-a', 'u-b']);
    expect(back.supportCount, 2);
    expect(back.rejecters, ['u-c']);
    expect(back.rejectCount, 1);
    expect(back.voteOf('u-a'), Vote.suport);
    expect(back.voteOf('u-c'), Vote.noSuport);
    expect(back.voteOf('u-z'), isNull);
    expect(back.photo, withPhoto.photo);
  });

  test('old stored incidents without the new fields still load', () {
    final json = sample.toJson()
      ..remove('author_id')
      ..remove('supporters')
      ..remove('rejecters')
      ..remove('photo');
    final back = Incident.fromJson(json);
    expect(back.authorId, '');
    expect(back.supporters, isEmpty);
    expect(back.rejecters, isEmpty);
    expect(back.photo, isNull);
  });

  test('each user has at most one vote, and delete removes the incident', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalIncidentRepository();
    await repo.add(sample);

    await repo.setVote('inc-1', 'u-a', Vote.suport);
    final twice = await repo.setVote('inc-1', 'u-a', Vote.suport);
    expect(twice.supporters, ['u-a']); // votar dos veces no cuenta doble

    final changed = await repo.setVote('inc-1', 'u-a', Vote.noSuport);
    expect(changed.supporters, isEmpty); // cambiar de voto lo mueve
    expect(changed.rejecters, ['u-a']);

    await repo.setVote('inc-1', 'u-b', Vote.suport);
    final withdrawn = await repo.setVote('inc-1', 'u-a', null);
    expect(withdrawn.rejecters, isEmpty);
    expect(withdrawn.supporters, ['u-b']);
    expect((await repo.fetchAll()).single.supporters, ['u-b']);

    await repo.delete('inc-1');
    expect(await repo.fetchAll(), isEmpty);
  });

  test('UserIdentity is generated once and then stays the same', () async {
    SharedPreferences.setMockInitialValues({});
    final first = await UserIdentity.load();
    expect(first, startsWith('u-'));
    expect(await UserIdentity.load(), first);
  });

  test('with the backend, demo incidents are never uploaded on their own', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalIncidentRepository();
    await repo.add(sample);
    await DemoIncidents.seedIfNeeded(repo); // l'app sempre té backend: no fa res
    expect((await repo.fetchAll()).map((i) => i.id), ['inc-1']);
  });

  test('demo incidents belong to others and can be removed', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = LocalIncidentRepository();
    await repo.add(sample); // una incidencia "real" que no se debe tocar

    await DemoIncidents.seed(repo);
    await DemoIncidents.seed(repo); // segunda vez: no duplica
    final all = await repo.fetchAll();
    final demo = all.where((i) => i.isDemo).toList();
    expect(demo, hasLength(DemoIncidents.build(DateTime.now()).length));
    expect(demo.every((i) => i.authorId != 'u-me'), isTrue);
    for (final i in demo) {
      // nadie vota la suya ni vota a favor y en contra a la vez
      expect(i.supporters, isNot(contains(i.authorId)));
      expect(i.rejecters, isNot(contains(i.authorId)));
      expect(i.supporters.toSet().intersection(i.rejecters.toSet()), isEmpty);
    }
    expect(demo.where((i) => i.rejectCount > 0), isNotEmpty);
    expect(demo.where((i) => i.poiId == null), isNotEmpty); // hay de calle
    expect(demo.where((i) => i.poiId != null), isNotEmpty); // y de contenedor/parada

    await DemoIncidents.removeAll(repo);
    expect((await repo.fetchAll()).map((i) => i.id), ['inc-1']);
  });
}
