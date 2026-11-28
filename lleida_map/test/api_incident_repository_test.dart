import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/data/api/api_client.dart';
import 'package:lleida_civic/data/api/api_incident_repository.dart';
import 'package:lleida_civic/models/incident.dart';

/// Un punt de `GET /reports/map`, com el dona el backend.
Map<String, dynamic> pin({
  String id = 'r1',
  String type = 'contenidorPle',
  String status = 'open',
  String? photo,
  String? myVote,
}) =>
    {
      'id': id,
      'title': 'Contenidor ple',
      'incident_type': type,
      'category': 'bins',
      'status': status,
      'latitude': 41.6176,
      'longitude': 0.62,
      'poi_id': 'osm-node-1',
      'neighborhood': 'Centre Històric',
      'cover_photo_url': photo,
      'like_count': 3,
      'no_support_count': 1,
      'comment_count': 0,
      'liked_by_me': myVote == 'support',
      'my_vote': myVote,
      'created_at': '2026-11-28T10:00:00Z',
      'author': {'id': 'u1', 'username': 'anna', 'display_name': 'Anna', 'avatar_url': null},
      'description': 'Desborda',
    };

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  late List<http.BaseRequest> sent;
  late Map<String, http.Response Function(http.Request)> routes;

  ApiIncidentRepository repo({String base = 'http://api.test', String? token = 'tok'}) =>
      ApiIncidentRepository(ApiClient(
        baseUrl: base,
        token: () async => token,
        httpClient: MockClient((request) async {
          sent.add(request);
          final handler = routes['${request.method} ${request.url.path}'];
          return handler == null ? json({'detail': 'Not Found'}, 404) : handler(request);
        }),
      ));

  setUp(() {
    sent = [];
    routes = {};
  });

  test('fetchAll turns map pins into incidents', () async {
    routes['GET /reports/map'] = (_) => json({
          'pins': [
            pin(photo: '/media/reports/r1/a.jpg', myVote: 'no_support'),
            pin(id: 'r2', type: 'somethingNew', status: 'in_progress'),
          ],
          'truncated': false,
        });

    final [a, b] = await repo().fetchAll();

    expect(sent.single.url.queryParameters['bbox'], '0.40,41.54,0.72,41.74');
    expect(a.type, IncidentType.contenidorPle);
    expect(a.position, const LatLng(41.6176, 0.62));
    expect(a.poiId, 'osm-node-1');
    expect(a.photoUrl, 'http://api.test/media/reports/r1/a.jpg');
    expect((a.supportCount, a.rejectCount), (3, 1));
    expect(a.voteOf('anyone-logged-in'), Vote.noSuport);
    expect(a.voteOf(null), isNull);
    expect((a.authorId, a.authorName, a.neighborhood), ('u1', 'Anna', 'Centre Històric'));
    expect(b.type, IncidentType.altres); // a type this version of the app doesn't know
    expect(b.status, IncidentStatus.enCurs);
    expect(b.isOpen, isTrue); // in progress stays on the map
  });

  test('fetchAll reuses a recent list, with votes and deletions applied', () async {
    routes['GET /reports/map'] = (_) => json({'pins': [pin(), pin(id: 'r2')], 'truncated': false});
    routes['PUT /reports/r1/vote'] =
        (_) => json({'my_vote': 'support', 'like_count': 4, 'no_support_count': 1});
    routes['DELETE /reports/r2'] = (_) => http.Response('', 204);
    routes['POST /reports'] = (_) => json(pin(id: 'r3'), 201);
    final r = repo();
    int mapCalls() => sent.where((q) => q.url.path == '/reports/map').length;

    await Future.wait([r.fetchAll(), r.fetchAll(), r.fetchAll()]);
    expect(mapCalls(), 1);

    await r.setVote('r1', 'me', Vote.suport);
    await r.delete('r2');
    final list = await r.fetchAll();
    expect(mapCalls(), 1);
    expect([for (final i in list) i.id], ['r1']);
    expect(list.single.supportCount, 4);

    await r.add(Incident(
        id: 'x', type: IncidentType.altres, position: const LatLng(41.6, 0.6), createdAt: DateTime.now()));
    await r.fetchAll();
    expect(mapCalls(), 2); // a new incident: read the list again
  });

  test('a failed fetchAll is retried next time', () async {
    var fail = true;
    routes['GET /reports/map'] =
        (_) => fail ? json({'detail': 'boom'}, 500) : json({'pins': [pin()], 'truncated': false});
    final r = repo();
    await expectLater(r.fetchAll(), throwsA(isA<ApiException>()));
    fail = false;
    expect(await r.fetchAll(), hasLength(1));
  });

  test('requests carry the token, and the tunnel header only for dev tunnels', () async {
    routes['GET /reports/map'] = (_) => json({'pins': [], 'truncated': false});

    await repo().fetchAll();
    expect(sent.last.headers['Authorization'], 'Bearer tok');
    expect(sent.last.headers.containsKey('X-Tunnel-Skip-AntiPhishing-Page'), isFalse);

    await repo(base: 'https://abc-8000.euw.devtunnels.ms/', token: null).fetchAll();
    expect(sent.last.url.toString(), startsWith('https://abc-8000.euw.devtunnels.ms/reports/map'));
    expect(sent.last.headers.containsKey('Authorization'), isFalse);
    expect(sent.last.headers['X-Tunnel-Skip-AntiPhishing-Page'], 'true');
  });

  test('add creates the report, uploads the photo and returns the stored incident', () async {
    routes['POST /reports'] = (_) => json(pin(id: 'server-id'), 201);
    routes['POST /reports/server-id/photos'] = (_) => json([{'id': 'p1'}], 201);
    routes['GET /reports/server-id'] = (_) => json(pin(id: 'server-id', photo: '/media/x.jpg'));

    final saved = await repo().add(Incident(
      id: 'inc-local',
      type: IncidentType.calcada,
      position: const LatLng(41.61, 0.63),
      createdAt: DateTime.now(),
      description: '  Forat  ',
      photo: Uint8List.fromList([1, 2, 3]),
    ));

    final create = sent.first as http.Request;
    expect(jsonDecode(create.body), {
      'incident_type': 'calcada',
      'latitude': 41.61,
      'longitude': 0.63,
      'poi_id': null,
      'description': 'Forat',
    });
    final upload = sent[1] as http.Request; // MockClient hands multipart over already encoded
    expect(upload.url.path, '/reports/server-id/photos');
    expect(upload.headers['content-type'], startsWith('multipart/form-data'));
    expect(upload.body, contains('name="files"; filename="foto.jpg"'));
    expect(saved.id, 'server-id');
    expect(saved.photoUrl, 'http://api.test/media/x.jpg');
  });

  test('a failed photo upload still keeps the incident', () async {
    routes['POST /reports'] = (_) => json(pin(id: 'server-id'), 201);
    routes['POST /reports/server-id/photos'] = (_) => json({'detail': 'unsupported_image'}, 415);

    final saved = await repo().add(Incident(
      id: 'x',
      type: IncidentType.calcada,
      position: const LatLng(41.61, 0.63),
      createdAt: DateTime.now(),
      photo: Uint8List.fromList([1]),
    ));
    expect(saved.id, 'server-id');
  });

  test('setVote sends the vote and returns the incident with the new counts', () async {
    routes['GET /reports/map'] = (_) => json({'pins': [pin()], 'truncated': false});
    routes['PUT /reports/r1/vote'] =
        (_) => json({'my_vote': 'support', 'like_count': 4, 'no_support_count': 0});
    final r = repo();
    await r.fetchAll();

    final updated = await r.setVote('r1', 'ignored', Vote.suport);

    expect(jsonDecode((sent.last as http.Request).body), {'vote': 'support'});
    expect((updated.supportCount, updated.rejectCount), (4, 0));
    expect(updated.voteOf('me'), Vote.suport);
    expect(updated.description, 'Desborda'); // the rest is kept

    routes['PUT /reports/r1/vote'] =
        (_) => json({'my_vote': null, 'like_count': 3, 'no_support_count': 0});
    await r.setVote('r1', 'ignored', null);
    expect(jsonDecode((sent.last as http.Request).body), {'vote': null});
  });

  test('API errors become readable messages', () async {
    routes['PUT /reports/r1/vote'] = (_) => json({'detail': 'cannot_vote_own_report'}, 422);
    routes['DELETE /reports/r1'] = (_) => json({'detail': 'Not authenticated'}, 401);
    routes['POST /reports'] = (_) => json({'detail': 'too_many_photos (max 6)'}, 422);

    await expectLater(
      repo().setVote('r1', 'me', Vote.suport),
      throwsA(predicate((e) => '$e' == 'No pots votar la teva pròpia incidència')),
    );
    await expectLater(
      repo().delete('r1'),
      throwsA(isA<ApiException>().having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)),
    );
    await expectLater(
      repo().add(Incident(
          id: 'x', type: IncidentType.altres, position: const LatLng(0, 0), createdAt: DateTime.now())),
      throwsA(predicate((e) => e is ApiException && e.code == 'too_many_photos')),
    );
  });

  test('no connection is an ApiException too', () async {
    final offline = ApiIncidentRepository(ApiClient(
      baseUrl: 'http://api.test',
      httpClient: MockClient((_) async => throw http.ClientException('offline')),
    ));
    await expectLater(
      offline.fetchAll(),
      throwsA(predicate((e) => '$e' == 'No hi ha connexió amb el servidor')),
    );
  });
}
