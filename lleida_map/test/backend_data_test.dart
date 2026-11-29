import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/core/auth/auth_service.dart';
import 'package:lleida_civic/core/auth/session_controller.dart';
import 'package:lleida_civic/core/config.dart';
import 'package:lleida_civic/data/api/api_client.dart';
import 'package:lleida_civic/data/api/api_incident_repository.dart';
import 'package:lleida_civic/data/api/api_user_poi_store.dart';
import 'package:lleida_civic/data/api/map_incident_adapter.dart';
import 'package:lleida_civic/data/demo_incidents.dart';
import 'package:lleida_civic/data/incident_repository.dart';
import 'package:lleida_civic/data/user_identity.dart';
import 'package:lleida_civic/data/user_poi_repository.dart';
import 'package:lleida_civic/data/poi_repository.dart';
import 'package:lleida_civic/features/feed/state/step_tracker.dart';
import 'package:lleida_civic/features/feed/widgets/steps_card.dart';
import 'package:lleida_civic/l10n/l10n.dart';
import 'package:lleida_civic/models/incident.dart';
import 'package:lleida_civic/models/poi.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response json(Object? body, [int status = 200]) => http.Response(jsonEncode(body), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

/// Un repositori en memòria que apunta què li demanen.
class RecordingRepository implements IncidentRepository {
  RecordingRepository([List<Incident>? initial]) : items = [...?initial];

  final List<Incident> items;
  final calls = <String>[];

  @override
  Future<List<Incident>> fetchAll() async {
    calls.add('fetchAll');
    return [...items];
  }

  @override
  Future<Incident> add(Incident incident) async {
    calls.add('add ${incident.id}');
    final saved = _incident('backend-${items.length + 1}', author: incident.authorId);
    items.add(saved);
    return saved;
  }

  @override
  Future<Incident> setVote(String incidentId, String userId, Vote? vote) async {
    calls.add('vote $incidentId');
    return items.firstWhere((i) => i.id == incidentId);
  }

  @override
  Future<void> delete(String incidentId) async {
    calls.add('delete $incidentId');
    items.removeWhere((i) => i.id == incidentId);
  }
}

Incident _incident(String id, {String author = 'u1'}) => Incident(
      id: id,
      type: IncidentType.enllumenat,
      position: const LatLng(41.6176, 0.62),
      createdAt: DateTime(2026, 11, 28),
      authorId: author,
    );

/// Un AuthService que sempre té sessió.
class SignedInAuth implements AuthService {
  bool signedIn = true;

  @override
  Future<bool> restore() async => signedIn;

  @override
  Future<bool> login() async => signedIn = true;

  @override
  Future<void> logout() async => signedIn = false;

  @override
  Future<String?> accessToken() async => signedIn ? 'tok' : null;
}

Widget app(Widget child) => MaterialApp(
      locale: const Locale('ca'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  group('MapIncidentAdapter', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('demo incidents are neither sent nor shown', () async {
      final inner = RecordingRepository([_incident('r1'), _incident('demo-inc-9', author: 'demo-veina-1')]);
      final map = MapIncidentAdapter(inner);

      final demo = DemoIncidents.build(DateTime(2026, 11, 28)).first;
      expect(await map.add(demo), same(demo));
      await map.delete('demo-inc-1');

      expect([for (final i in await map.fetchAll()) i.id], ['r1']);
      expect(inner.calls.where((c) => c != 'fetchAll'), isEmpty);
    });

    test("the map's debug seeding does nothing", () async {
      expect(kDebugMode, isTrue); // seedIfNeeded only runs in debug, like the tests
      final inner = RecordingRepository([_incident('r1')]);
      final map = MapIncidentAdapter(inner);

      await DemoIncidents.seedIfNeeded(map);
      await DemoIncidents.seed(map);
      await DemoIncidents.removeAll(map);

      expect(inner.calls.where((c) => c != 'fetchAll'), isEmpty);
      expect([for (final i in await map.fetchAll()) i.id], ['r1']);
    });

    test('real incidents pass through, and the local id the map keeps reaches the backend one', () async {
      final inner = RecordingRepository([_incident('r1')]);
      final map = MapIncidentAdapter(inner);

      final saved = await map.add(_incident('inc-123', author: 'me'));
      expect(saved.id, 'backend-2');
      await map.setVote('r1', 'me', Vote.suport);
      await map.delete('inc-123'); // the map deletes the copy it kept, with its local id

      expect(inner.calls, ['add inc-123', 'vote r1', 'delete backend-2']);
      expect([for (final i in await map.fetchAll()) i.id], ['r1']);
    });

    test('shares the cache of the ApiIncidentRepository it wraps', () async {
      var mapCalls = 0;
      final api = ApiClient(
        baseUrl: 'http://api.test',
        httpClient: MockClient((request) async {
          if (request.url.path == '/reports/map') {
            mapCalls++;
            return json({'pins': [], 'truncated': false});
          }
          return json({'detail': 'Not Found'}, 404);
        }),
      );
      final feed = ApiIncidentRepository(api);
      final map = MapIncidentAdapter(feed);
      await feed.fetchAll();
      await map.fetchAll();
      expect(mapCalls, 1);
    });
  });

  group('ApiUserPoiStore', () {
    late List<http.Request> sent;
    late Map<String, http.Response Function(http.Request)> routes;

    ApiUserPoiStore store() => ApiUserPoiStore(ApiClient(
          baseUrl: 'http://api.test',
          token: () async => 'tok',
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

    Map<String, dynamic> item(String id, {String layer = 'vidre', Object? tags}) => {
          'id': id,
          'layer': layer,
          'lat': 41.61,
          'lon': 0.62,
          'name': null,
          'tags': tags ?? {'amenity': 'recycling', 'recycling:glass_bottles': 'yes', 'source': 'user'},
          'author': {'id': 'u1', 'username': 'anna'},
          'created_at': '2026-11-28T10:00:00Z',
        };

    test('load reads GET /pois for Lleida', () async {
      routes['GET /pois'] = (_) => json({
            'items': [
              item('user-1'),
              item('user-2', layer: 'paper', tags: {'recycling:paper': 'yes', 'height': 2}),
              item('user-3', layer: 'unknownLayer'), // a newer layer: skipped
            ],
            'truncated': false,
          });

      final pois = await store().load();

      expect(sent.single.url.queryParameters['bbox'], '0.40,41.54,0.72,41.74');
      expect([for (final p in pois) p.id], ['user-1', 'user-2']);
      expect(pois.first.layer, PoiLayer.vidre);
      expect(pois.first.position, const LatLng(41.61, 0.62));
      expect(pois.every((p) => p.isUserAdded), isTrue);
      expect(pois.last.tags['height'], '2');
    });

    test('the map sees OSM and the citizens\' containers together', () async {
      routes['GET /pois'] = (_) => json({'items': [item('user-1')], 'truncated': false});
      final combined = CombinedPoiRepository(base: _OnePoi(), userStore: store());
      expect([for (final p in await combined.fetchAll()) p.id], ['osm-1', 'user-1']);
    });

    test('a backend without /pois yet leaves only the OSM points', () async {
      expect(await store().load(), isEmpty);
    });

    test('add posts the poi fields', () async {
      routes['POST /pois'] = (r) => json({...jsonDecode(r.body) as Map<String, dynamic>, 'author': null}, 201);
      const poi = Poi(
        id: 'user-9',
        layer: PoiLayer.vidre,
        position: LatLng(41.62, 0.63),
        tags: {'recycling:glass_bottles': 'yes', 'source': 'user'},
      );

      await store().add(poi);

      final request = sent.single;
      expect(request.headers['Authorization'], 'Bearer tok');
      expect(jsonDecode(request.body), {
        'id': 'user-9',
        'layer': 'vidre',
        'lat': 41.62,
        'lon': 0.63,
        'name': null,
        'tags': {'recycling:glass_bottles': 'yes', 'source': 'user'},
      });
    });

    test('errors are readable', () async {
      const poi = Poi(id: 'user-9', layer: PoiLayer.vidre, position: LatLng(41.62, 0.63));
      for (final (status, code, message) in [
        (422, 'location_outside_lleida', 'Ha de ser dins del terme municipal de Lleida'),
        (409, 'poi_exists', 'Aquest contenidor ja està afegit'),
        (429, 'daily_limit_reached', "Ja has arribat al límit d'avui per a aquesta acció"),
        (401, 'not_authenticated', 'Cal iniciar sessió'),
      ]) {
        routes['POST /pois'] = (_) => json({'detail': code}, status);
        await expectLater(store().add(poi), throwsA(predicate((e) => e is ApiException && '$e' == message)));
      }
      expect(const ApiException(404, 'poi_not_found').message, 'Aquest contenidor ja no existeix');

      routes['GET /pois'] = (_) => json({'detail': 'boom'}, 500);
      await expectLater(store().load(), throwsA(isA<ApiException>()));
    });
  });

  group('who the map thinks I am', () {
    late SignedInAuth auth;
    late bool onboarded;

    SessionController session() => SessionController(
          auth: auth,
          saveMapUserId: SessionController.writeMapUserId, // as main.dart
          api: ApiClient(
            baseUrl: 'http://api.test',
            token: auth.accessToken,
            httpClient: MockClient((request) async {
              if (request.url.path != '/me') return json({'detail': 'Not Found'}, 404);
              return json({
                'needs_onboarding': !onboarded,
                'user': onboarded
                    ? {'id': 'backend-user-1', 'username': 'mireia', 'display_name': null, 'avatar_url': null}
                    : null,
                'permissions': [],
              });
            }),
          ),
        );

    setUp(() {
      auth = SignedInAuth();
      onboarded = true;
      SharedPreferences.setMockInitialValues({'user_id': 'u-anonymous'});
    });

    test('signing in writes the backend id where UserIdentity reads it; signing out removes it', () async {
      final s = session();
      final prefs = await SharedPreferences.getInstance();
      String? idWhenNotified;
      s.addListener(() {
        if (s.isSignedIn) idWhenNotified = prefs.getString('user_id');
      });

      await s.start();
      expect(s.status, SessionStatus.signedIn);
      expect(idWhenNotified, 'backend-user-1'); // already there when AppShell rebuilds the map
      expect(await UserIdentity.load(), 'backend-user-1');

      await s.signOut();
      expect(prefs.containsKey('user_id'), isFalse);
      final anonymous = await UserIdentity.load();
      expect(anonymous, isNot('backend-user-1'));
      expect(anonymous, startsWith('u-'));
    });

    test('without a session (or before onboarding) the map has no backend id', () async {
      auth.signedIn = false;
      await session().start();
      expect((await SharedPreferences.getInstance()).containsKey('user_id'), isFalse);

      auth.signedIn = true;
      onboarded = false;
      SharedPreferences.setMockInitialValues({'user_id': 'backend-user-1'});
      final s = session();
      await s.start();
      expect(s.status, SessionStatus.needsOnboarding);
      expect((await SharedPreferences.getInstance()).containsKey('user_id'), isFalse);
    });
  });

  group('AppConfig', () {
    test('without API_BASE_URL the app talks to the local development backend', () {
      expect(AppConfig.definedApiBaseUrl, isEmpty); // no --dart-define in tests
      expect(AppConfig.useApi, isTrue);
      expect(AppConfig.resolveApiBaseUrl('', isWeb: true, platform: TargetPlatform.android),
          'http://127.0.0.1:8080');
      expect(AppConfig.resolveApiBaseUrl('', isWeb: false, platform: TargetPlatform.linux),
          'http://127.0.0.1:8080');
      expect(AppConfig.resolveApiBaseUrl('', isWeb: false, platform: TargetPlatform.android),
          'http://10.0.2.2:8080');
      expect(AppConfig.resolveApiBaseUrl('  ', isWeb: false, platform: TargetPlatform.iOS),
          'http://127.0.0.1:8080');
    });

    test('API_BASE_URL wins (release builds get it from the deploy)', () {
      expect(AppConfig.resolveApiBaseUrl('https://api.example.cat', isWeb: true, platform: TargetPlatform.linux),
          'https://api.example.cat');
      expect(
          AppConfig.resolveApiBaseUrl('https://api.example.cat', isWeb: false, platform: TargetPlatform.android),
          'https://api.example.cat');
    });
  });

  group('StepsCard', () {
    testWidgets('hidden without a step sensor (web, desktop): no sample numbers', (tester) async {
      final tracker = StepTracker();
      debugDefaultTargetPlatformOverride = TargetPlatform.linux; // desktop: no step sensor
      await tracker.start();
      debugDefaultTargetPlatformOverride = null;
      expect((tracker.live, tracker.today, tracker.month), (false, 0, 0));

      await tester.pumpWidget(app(StepsCard(tracker: tracker, showMonth: true)));
      expect(find.text("Passos d'avui"), findsNothing);
      expect(find.textContaining('6.240'), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('without permission it only says so', (tester) async {
      final tracker = StepTracker()..permissionDenied = true;
      await tester.pumpWidget(app(StepsCard(tracker: tracker)));
      expect(find.text("Activa el permís d'activitat física per comptar els teus passos."), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('shown with the real steps', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final tracker = StepTracker(source: Stream.value(1000));
      await tester.runAsync(() async {
        await tracker.start();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      expect(tracker.live, isTrue);
      await tester.pumpWidget(app(StepsCard(tracker: tracker)));
      expect(find.text("Passos d'avui"), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
    });
  });
}

class _OnePoi implements PoiRepository {
  @override
  Future<List<Poi>> fetchAll() async =>
      const [Poi(id: 'osm-1', layer: PoiLayer.busStop, position: LatLng(41.6, 0.6))];

  @override
  Future<void> add(Poi poi) async {}
}
