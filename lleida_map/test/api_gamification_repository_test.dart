import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/data/api/api_client.dart';
import 'package:lleida_civic/data/api/api_gamification_repository.dart';
import 'package:lleida_civic/data/incident_repository.dart';
import 'package:lleida_civic/features/feed/feed.dart';
import 'package:lleida_civic/features/feed/models/reward.dart';
import 'package:lleida_civic/models/incident.dart';

/// Ara, per als tests: totes les dates relatives a aquest moment.
final now = DateTime.utc(2026, 11, 29, 10);

/// Un `ActionResult`, com el dona el backend (docs/integration-contract.md).
Map<String, dynamic> actionResult({
  String action = 'public_transport',
  int base = 8,
  int streak = 2,
  int surprise = 0,
  int verifiedBonus = 8,
  int challenge = 0,
  bool verified = true,
  Map<String, dynamic>? place = const {'id': 'L3-12', 'kind': 'bus', 'name': 'Parada Rambla Ferran'},
  DateTime? at,
  int points = 143,
  int balance = 83,
}) =>
    {
      'action': action,
      'base_points': base,
      'streak_bonus': streak,
      'surprise_bonus': surprise,
      'verified_bonus': verifiedBonus,
      'challenge_bonus': challenge,
      'total': base + streak + surprise + verifiedBonus + challenge,
      'verified': verified,
      'place': place,
      'occurred_at': (at ?? now).toIso8601String(),
      'points': points,
      'balance': balance,
      'level': 2,
      'streak_days': 3,
    };

Map<String, dynamic> author(String id, String username, {String? neighborhood = 'Cappont'}) => {
      'id': id,
      'username': username,
      'display_name': username.toUpperCase(),
      'avatar_url': '/media/avatars/$id.jpg',
      'neighborhood': neighborhood,
    };

Map<String, dynamic> rewardOut({String id = 'rw-1', String kind = 'culture', int cost = 120}) => {
      'id': id,
      'shop': 'Llibreria La Fatxenda',
      'title': '10% de descompte en llibres',
      'cost': cost,
      'neighborhood': 'Centre Històric',
      'kind': kind,
      'active': true,
    };

Map<String, dynamic> voucherOut({String code = 'LL-7KQ-M3P', String? usedAt}) => {
      'code': code,
      'reward': rewardOut(),
      'created_at': '2026-11-20T09:00:00Z',
      'expires_at': '2026-12-20T09:00:00Z',
      'used_at': usedAt,
    };

http.Response json(Object body, [int status = 200]) => http.Response(jsonEncode(body), status,
    headers: {'content-type': 'application/json; charset=utf-8'});

http.Response error(String code, int status) => json({'detail': code}, status);

class _MemoryIncidents implements IncidentRepository {
  final List<Incident> items = [];

  @override
  Future<List<Incident>> fetchAll() async => List.of(items);

  @override
  Future<Incident> add(Incident incident) async {
    items.add(incident);
    return incident;
  }

  @override
  Future<Incident> setVote(String incidentId, String userId, Vote? vote) async =>
      items.firstWhere((i) => i.id == incidentId);

  @override
  Future<void> delete(String incidentId) async => items.removeWhere((i) => i.id == incidentId);
}

void main() {
  late List<http.Request> sent;
  late Map<String, http.Response Function(http.Request)> routes;

  ApiClient client() => ApiClient(
        baseUrl: 'http://api.test',
        token: () async => 'tok',
        httpClient: MockClient((request) async {
          sent.add(request);
          final handler = routes['${request.method} ${request.url.path}'];
          return handler == null ? error('Not Found', 404) : handler(request);
        }),
      );

  ApiGamificationRepository repo() => ApiGamificationRepository(client(), clock: () => now);

  Map<String, dynamic> bodyOf(http.Request r) => jsonDecode(r.body) as Map<String, dynamic>;

  setUp(() {
    sent = [];
    routes = {};
  });

  group('registerAction', () {
    test('posts the action in snake_case with the raw QR code and returns the server breakdown', () async {
      routes['POST /actions'] = (_) => json(actionResult(surprise: 16, challenge: 25), 201);
      const code = 'lleida:bus:L3-12:3f9a0c41d2b7e865';

      final o = (await repo().registerAction(CivicActionType.publicTransport, qrCode: ' $code '))!;

      expect(bodyOf(sent.single), {'action': 'public_transport', 'qr_code': code});
      expect(o.action, CivicActionType.publicTransport);
      expect((o.reward.basePoints, o.reward.streakBonus, o.reward.surpriseBonus, o.reward.verifiedBonus),
          (8, 2, 16, 8));
      expect(o.challengeBonus, 25);
      expect(o.total, 59);
      expect(o.verified, isTrue);
      expect((o.place!.id, o.place!.kind, o.place!.name), ('L3-12', 'bus', 'Parada Rambla Ferran'));
      expect((o.points, o.balance, o.level, o.streakDays), (143, 83, 2, 3));
      expect(o.pointsBefore, 143 - 59);
      expect(o.occurredAt, now);
    });

    test('every manual action has its API name, and no qr_code without a code', () async {
      routes['POST /actions'] = (r) => json(actionResult(action: bodyOf(r)['action'] as String, place: null));
      final r = repo();
      for (final (action, name) in [
        (CivicActionType.recycle, 'recycle'),
        (CivicActionType.publicTransport, 'public_transport'),
        (CivicActionType.walk, 'walk'),
        (CivicActionType.localShop, 'local_shop'),
        (CivicActionType.shareStats, 'share_stats'),
      ]) {
        final o = await r.registerAction(action);
        expect(bodyOf(sent.last), {'action': name});
        expect(o!.action, action);
        expect(o.place, isNull);
      }
    });

    test('automatic actions are never posted: they are read from /me/actions', () async {
      routes['GET /me/actions'] = (_) => json({
            'items': [
              actionResult(action: 'recycle', place: null, at: now.subtract(const Duration(seconds: 5))),
              actionResult(
                  action: 'report', base: 20, streak: 8, verifiedBonus: 0, verified: false, place: null,
                  at: now.subtract(const Duration(seconds: 10)), points: 128),
              actionResult(action: 'report', place: null, at: now.subtract(const Duration(minutes: 30))),
            ],
            'next_cursor': null,
          });
      final r = repo();

      final o = (await r.registerAction(CivicActionType.report))!;

      expect(sent.single.method, 'GET');
      expect(sent.single.url.queryParameters['limit'], '5');
      expect(sent.any((q) => q.url.path == '/actions'), isFalse);
      expect((o.action, o.total, o.points), (CivicActionType.report, 28, 128));

      // The same award is not shown twice, and the old one is out of the window.
      expect(await r.registerAction(CivicActionType.report), isNull);
      expect(await r.registerAction(CivicActionType.confirmReport), isNull);
      expect(sent.where((q) => q.method == 'POST'), isEmpty);
    });

    test('confirm and resolved are automatic too; a failed lookup is just no toast', () async {
      routes['GET /me/actions'] = (_) => json({
            'items': [
              actionResult(action: 'report_resolved', base: 30, streak: 0, verifiedBonus: 0, place: null),
              actionResult(action: 'confirm_report', base: 5, streak: 0, verifiedBonus: 0, place: null),
            ],
          });
      final r = repo();
      expect((await r.registerAction(CivicActionType.confirmReport))!.total, 5);
      expect((await r.registerAction(CivicActionType.reportResolved))!.total, 30);

      routes['GET /me/actions'] = (_) => error('onboarding_required', 403);
      expect(await r.registerAction(CivicActionType.confirmReport), isNull);
      routes['GET /me/actions'] = (_) => error('Not authenticated', 401);
      expect(await r.registerAction(CivicActionType.report), isNull);
    });

    test('server refusals become readable errors', () async {
      final r = repo();
      Future<void> refused(String code, int status, String message, CivicActionType action) async {
        routes['POST /actions'] = (_) => error(code, status);
        await expectLater(
          r.registerAction(action, qrCode: 'lleida:comerc:x:3f9a0c41d2b7e865'),
          throwsA(isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', status)
              .having((e) => e.message, 'message', message)),
        );
      }

      await refused('invalid_qr', 422, 'Aquest QR no és vàlid', CivicActionType.localShop);
      await refused('qr_required', 422, 'Cal escanejar el QR del comerç', CivicActionType.localShop);
      await refused('action_is_automatic', 422, "Aquests punts ja te'ls dona l'app automàticament",
          CivicActionType.recycle);
      await refused('daily_limit_reached', 429, "Ja has arribat al límit d'avui per a aquesta acció",
          CivicActionType.recycle);
      await refused('place_used_recently', 429,
          'Ja has fet servir aquest QR fa poc. Torna-ho a provar més tard', CivicActionType.publicTransport);
      await refused('Not authenticated', 401, 'Cal iniciar sessió', CivicActionType.walk);
      await refused('onboarding_required', 403, "Primer tria un nom d'usuari", CivicActionType.walk);
    });
  });

  group('points and stats', () {
    test('pointsStatus and balance read /me/points', () async {
      routes['GET /me/points'] = (_) => json({
            'points': 143,
            'balance': 83,
            'level': 2,
            'next_level_points': 300,
            'streak_days': 3,
            'streak_freezes': 1,
            'actions_today': 2,
          });
      final s = await repo().pointsStatus();
      expect((s.points, s.balance, s.level, s.nextLevelPoints, s.streakDays, s.streakFreezes, s.actionsToday),
          (143, 83, 2, 300, 3, 1, 2));
      expect(await repo().balance(), 83);
    });

    test('weeklyStats reads /me/stats/weekly', () async {
      routes['GET /me/stats/weekly'] =
          (_) => json({'bus_trips': 4, 'recycled_kg': 3.6, 'reports': 2, 'resolved_reports': 1});
      final s = await repo().weeklyStats();
      expect((s.busTrips, s.recycledKg, s.reports, s.resolvedReports), (4, 3.6, 2, 1));
    });

    test('monthlyWrap reads /me/wrap/monthly', () async {
      routes['GET /me/wrap/monthly'] = (_) => json({
            'month': '2026-11-01',
            'stats': {'bus_trips': 20, 'recycled_kg': 12, 'reports': 5, 'resolved_reports': 3},
            'points': 410,
            'kudos_received': 17,
            'longest_streak': 9,
            'top_category': 'contenidorPle',
            'favourite_stop': 'Parada Rambla Ferran',
            'neighborhood': 'Cappont',
            'top_percent': 12,
            'archetype': 'Guardiana de Cappont',
            'archetype_description': 'Detectes els problemes abans que ningú.',
          });
      final w = await repo().monthlyWrap();
      expect(w.month, DateTime(2026, 11));
      expect((w.points, w.kudosReceived, w.longestStreak, w.topPercent), (410, 17, 9, 12));
      expect(w.stats.recycledKg, 12.0);
      expect(w.topCategory, IncidentType.contenidorPle);
      expect((w.favouriteStop, w.neighborhood, w.archetype), ('Parada Rambla Ferran', 'Cappont', 'Guardiana de Cappont'));

      routes['GET /me/wrap/monthly'] = (_) => json({
            'month': '2026-11-01',
            'stats': {'bus_trips': 0, 'recycled_kg': 0, 'reports': 0, 'resolved_reports': 0},
            'points': 0,
            'kudos_received': 0,
            'longest_streak': 0,
            'top_category': 'aNewCategory',
            'favourite_stop': '',
            'neighborhood': 'Lleida',
            'top_percent': 100,
            'archetype': 'x',
            'archetype_description': 'y',
          });
      expect((await repo().monthlyWrap()).topCategory, IncidentType.altres);
    });

    test('signed out or before onboarding, personal data is neutral instead of an error', () async {
      for (final (code, status) in [('Not authenticated', 401), ('onboarding_required', 403)]) {
        for (final path in ['/me/points', '/me/stats/weekly', '/me/wrap/monthly', '/me/vouchers']) {
          routes['GET $path'] = (_) => error(code, status);
        }
        final r = repo();
        final s = await r.pointsStatus();
        expect((s.points, s.balance, s.streakDays), (0, 0, 0));
        expect(await r.balance(), 0);
        expect((await r.weeklyStats()).busTrips, 0);
        final wrap = await r.monthlyWrap();
        expect((wrap.points, wrap.month, wrap.neighborhood), (0, DateTime(2026, 11), 'Lleida'));
        expect(await r.vouchers(), isEmpty);
      }
    });

    test('other server errors still surface', () async {
      routes['GET /me/points'] = (_) => error('boom', 500);
      await expectLater(repo().pointsStatus(), throwsA(isA<ApiException>()));
    });
  });

  group('rankings and challenge', () {
    test('barriRanking reads /rankings/neighborhoods', () async {
      routes['GET /rankings/neighborhoods'] = (_) => json({
            'items': [
              {'neighborhood': 'Pardinyes', 'points': 12790, 'active_neighbours': 198},
              {'neighborhood': 'Cappont', 'points': 12000, 'active_neighbours': 213},
            ],
          });
      final [a, b] = await repo().barriRanking();
      expect(sent.single.url.queryParameters['days'], '30');
      expect((a.neighborhood, a.points, a.activeNeighbours), ('Pardinyes', 12790, 198));
      expect(b.neighborhood, 'Cappont');
    });

    test('neighbourRanking reads /rankings/users and keeps me at the end when I am not in the top', () async {
      routes['GET /rankings/users'] = (r) => json({
            'items': [
              {'position': 1, 'user': author('u3', 'aina'), 'points': 610},
              {'position': 2, 'user': author('u2', 'jordi'), 'points': 520},
            ],
            'me': r.url.queryParameters['scope'] == 'city'
                ? {'position': 57, 'user': author('me', 'mireia'), 'points': 105}
                : {'position': 2, 'user': author('u2', 'jordi'), 'points': 520},
          });
      final r = repo();

      final barri = await r.neighbourRanking();
      expect(sent.last.url.queryParameters, {'scope': 'neighborhood', 'days': '30', 'limit': '50'});
      expect(barri.map((s) => s.user.id), ['u3', 'u2'], reason: 'already in the list: not repeated');
      expect(barri.first.user.name, 'AINA');
      expect(barri.first.user.avatarUrl, 'http://api.test/media/avatars/u3.jpg');
      expect(barri.first.user.neighborhood, 'Cappont');

      final city = await r.neighbourRanking(cityWide: true);
      expect(sent.last.url.queryParameters['scope'], 'city');
      expect([for (final s in city) (s.user.id, s.position, s.points)],
          [('u3', 1, 610), ('u2', 2, 520), ('me', 57, 105)]);
    });

    test('rankings are public; without a session there is no "my neighbourhood"', () async {
      routes['GET /rankings/users'] = (r) => r.url.queryParameters['scope'] == 'neighborhood'
          ? error('neighborhood_required', 422)
          : json({'items': [{'position': 1, 'user': author('u3', 'aina'), 'points': 610}], 'me': null});
      routes['GET /rankings/neighborhoods'] = (_) => error('Not authenticated', 401);
      final r = repo();
      expect(await r.neighbourRanking(), isEmpty);
      expect(await r.neighbourRanking(cityWide: true), hasLength(1));
      expect(await r.barriRanking(), isEmpty);
    });

    test('dailyChallenge reads /challenges/today', () async {
      routes['GET /challenges/today'] =
          (_) => json({'action': 'public_transport', 'goal': 2, 'progress': 1, 'reward_points': 25, 'completed': false});
      final c = await repo().dailyChallenge();
      expect((c.action, c.goal, c.progress, c.rewardPoints, c.completed),
          (CivicActionType.publicTransport, 2, 1, 25, false));

      routes['GET /challenges/today'] =
          (_) => json({'action': 'confirm_report', 'goal': 3, 'progress': 3, 'reward_points': 25, 'completed': true});
      expect((await repo().dailyChallenge()).completed, isTrue);
    });
  });

  group('rewards and vouchers', () {
    test('rewards maps every kind', () async {
      routes['GET /rewards'] = (_) => json({
            'items': [
              for (final k in ['food', 'culture', 'sport', 'shop', 'transport', 'unknown']) rewardOut(id: k, kind: k),
            ],
          });
      final list = await repo().rewards();
      expect([for (final r in list) r.kind], [
        RewardKind.food,
        RewardKind.culture,
        RewardKind.sport,
        RewardKind.shop,
        RewardKind.transport,
        RewardKind.food, // a kind this version doesn't know
      ]);
      expect((list[1].shop, list[1].title, list[1].cost, list[1].neighborhood),
          ('Llibreria La Fatxenda', '10% de descompte en llibres', 120, 'Centre Històric'));
    });

    test('vouchers carry the server dates', () async {
      routes['GET /me/vouchers'] = (_) => json({
            'items': [voucherOut(code: 'LL-AAA-BBB', usedAt: '2026-11-21T12:00:00Z'), voucherOut()],
          });
      final [used, open] = await repo().vouchers();
      expect(used.code, 'LL-AAA-BBB');
      expect(used.usedAt, DateTime.utc(2026, 11, 21, 12));
      expect(used.used, isTrue);
      expect(used.valid, isFalse);
      expect(open.expiresAt, DateTime.utc(2026, 12, 20, 9));
      expect(open.reward.kind, RewardKind.culture);
      expect(open.qrData, 'lleida:val:LL-7KQ-M3P');
    });

    test('redeem posts to /rewards/{id}/redeem', () async {
      routes['POST /rewards/rw-1/redeem'] = (_) => json(voucherOut(), 201);
      final v = await repo().redeem('rw-1');
      expect(sent.single.method, 'POST');
      expect(v.code, 'LL-7KQ-M3P');
      expect(v.createdAt, DateTime.utc(2026, 11, 20, 9));
    });

    test('redeem errors are readable', () async {
      final r = repo();
      for (final (code, status, message) in [
        ('not_enough_points', 409, 'No tens prou punts'),
        ('reward_not_found', 404, 'Aquest premi ja no està disponible'),
        ('Not authenticated', 401, 'Cal iniciar sessió'),
      ]) {
        routes['POST /rewards/rw-1/redeem'] = (_) => error(code, status);
        await expectLater(r.redeem('rw-1'), throwsA(predicate((e) => '$e' == message)));
      }
    });

    test('voucher errors have messages too', () {
      expect(const ApiException(404, 'voucher_not_found').message, 'Aquest val no existeix');
      expect(const ApiException(409, 'voucher_used').message, "Aquest val ja s'ha fet servir");
      expect(const ApiException(409, 'voucher_expired').message, 'Aquest val ha caducat');
    });
  });

  test('the map reports through the controller and the toast shows the server numbers, counted once',
      () async {
    final points = {'points': 100, 'balance': 100, 'level': 2, 'next_level_points': 300,
        'streak_days': 4, 'streak_freezes': 0, 'actions_today': 0};
    routes['GET /me/points'] = (_) => json(points);
    routes['GET /challenges/today'] =
        (_) => json({'action': 'report', 'goal': 1, 'progress': 0, 'reward_points': 10, 'completed': false});
    routes['GET /rankings/neighborhoods'] = (_) => json({'items': []});
    routes['GET /rankings/users'] = (_) => json({'items': [], 'me': null});
    // Creating the report gave the points on the server, in the same transaction.
    routes['GET /me/actions'] = (_) => json({
          'items': [
            actionResult(
                action: 'report', base: 20, streak: 8, surprise: 40, verifiedBonus: 0, challenge: 10,
                verified: false, place: null, at: DateTime.now().toUtc(), points: 178, balance: 178),
          ],
        });
    final incidents = _MemoryIncidents();
    final c = FeedController(
      DemoFeedRepository(incidents: incidents, userId: Future.value('me')),
      game: ApiGamificationRepository(client()),
    );
    await c.load();
    expect(c.user!.points, 100);

    points['points'] = 178;
    points['balance'] = 178;
    final map = GamifiedIncidentRepository(incidents, onAction: c.onMapAction);
    await map.add(Incident(
      id: 'r-new',
      type: IncidentType.calcada,
      position: const LatLng(41.61, 0.62),
      createdAt: DateTime.now(),
      authorId: 'me',
    ));

    expect(sent.where((r) => r.method == 'POST'), isEmpty, reason: 'the app never posts automatic points');
    final event = c.rewards.value!;
    expect(event.total, 78);
    expect(event.result.surpriseBonus, 40);
    expect(event.challengeBonus, 10);
    expect(event.levelUp, isNull, reason: '100 → 178 stays in level 2');
    expect(c.user!.points, 178);
    expect(c.balance, 178);
  });
}
