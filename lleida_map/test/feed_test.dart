import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:lleida_civic/core/locale_controller.dart';
import 'package:lleida_civic/data/incident_repository.dart';
import 'package:lleida_civic/features/feed/feed.dart';
import 'package:lleida_civic/features/feed/models/barri_flow.dart';
import 'package:lleida_civic/features/feed/models/qr_place.dart';
import 'package:lleida_civic/features/feed/state/qr_verifier.dart';
import 'package:lleida_civic/features/feed/models/walk_savings.dart';
import 'package:lleida_civic/models/incident.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Random que sempre retorna el mateix valor, per controlar la sorpresa.
class _FixedRandom implements Random {
  _FixedRandom(this.value);
  final double value;

  @override
  double nextDouble() => value;
  @override
  int nextInt(int max) => 0;
  @override
  bool nextBool() => false;
}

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
  Future<Incident> setVote(String incidentId, String userId, Vote? vote) async {
    final i = items.indexWhere((x) => x.id == incidentId);
    final s = {...items[i].supporters}..remove(userId);
    final r = {...items[i].rejecters}..remove(userId);
    if (vote == Vote.suport) s.add(userId);
    if (vote == Vote.noSuport) r.add(userId);
    items[i] = items[i].copyWith(supporters: s.toList(), rejecters: r.toList());
    return items[i];
  }

  @override
  Future<void> delete(String incidentId) async => items.removeWhere((x) => x.id == incidentId);
}

FeedController _controller(IncidentRepository incidents) => FeedController(
      DemoFeedRepository(incidents: incidents, userId: Future.value('me')),
      engine: PointsEngine(random: _FixedRandom(0.99)),
    );

void main() {
  group('PointsEngine', () {
    final noSurprise = PointsEngine(random: _FixedRandom(0.99));

    test('dona els punts base sense ratxa', () {
      final r = noSurprise.reward(CivicActionType.report, streakDays: 0);
      expect(r.total, 20);
    });

    test('la ratxa suma +10% per dia fins a 10 dies', () {
      final r5 = noSurprise.reward(CivicActionType.recycle, streakDays: 5);
      final r30 = noSurprise.reward(CivicActionType.recycle, streakDays: 30);
      expect(r5.streakBonus, 5);
      expect(r30.streakBonus, 10);
    });

    test('el bonus sorpresa multiplica la base', () {
      final r = PointsEngine(random: _FixedRandom(0.0)).reward(CivicActionType.recycle, streakDays: 0);
      expect(r.isSurprise, isTrue);
      expect(r.total, 20); // x2
    });
  });

  group('Levels', () {
    test('calcula nivell i progrés', () {
      final p = Levels.progressFor(200);
      expect(p.current.index, 2);
      expect(p.remaining, 100);
      expect(p.fraction, closeTo(0.5, 0.001));
    });

    test('detecta la pujada de nivell', () {
      expect(Levels.levelUp(90, 110)?.index, 2);
      expect(Levels.levelUp(110, 120), isNull);
    });
  });

  group('LocaleController.resolve', () {
    test('idiomes suportats', () {
      expect(LocaleController.resolve([const Locale('es', 'ES')]).languageCode, 'es');
      expect(LocaleController.resolve([const Locale('ca')]).languageCode, 'ca');
      expect(LocaleController.resolve([const Locale('en', 'US')]).languageCode, 'en');
    });

    test('altres idiomes en anglès i per defecte català', () {
      expect(LocaleController.resolve([const Locale('fr')]).languageCode, 'en');
      expect(LocaleController.resolve(null).languageCode, 'ca');
      expect(LocaleController.resolve([]).languageCode, 'ca');
    });
  });

  group('FeedController', () {
    test('carrega el feed i en pot carregar més (scroll infinit)', () async {
      final c = _controller(_MemoryIncidents());
      await c.load();
      final first = c.posts.length;
      expect(first, greaterThan(0));
      expect(c.hasMore, isTrue);
      await c.loadMore();
      expect(c.posts.length, greaterThan(first));
      final ids = c.posts.map((p) => p.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'no hi ha posts duplicats');
    });

    test('confirmar una incidència suma punts i avança el repte', () async {
      final c = _controller(_MemoryIncidents());
      await c.load();
      final before = c.user!.points;
      final report = c.posts.firstWhere((p) => p.kind == PostKind.report && p.author.id != 'me');

      await c.confirmReport(report);

      expect(c.posts.firstWhere((p) => p.id == report.id).confirmedBy('me'), isTrue);
      expect(c.user!.points, greaterThan(before));
      expect(c.challenge!.progress, 1);
      expect(c.rewards.value, isNotNull);
    });

    test('les incidències del mapa surten al feed i es confirmen al mapa', () async {
      final incidents = _MemoryIncidents()
        ..items.add(Incident(
          id: 'real-1',
          type: IncidentType.contenidorPle,
          position: const LatLng(41.61, 0.62),
          createdAt: DateTime.now(),
          authorId: 'someone',
          description: 'Contenidor ple',
        ));
      final c = _controller(incidents);
      await c.load();
      final post = c.posts.firstWhere((p) => p.id == 'real-1');
      expect(post.perspectives, isNotEmpty);

      await c.confirmReport(post);
      expect(incidents.items.single.supporters, contains('me'));
    });

    test('reportar des del mapa dona punts', () async {
      final c = _controller(_MemoryIncidents());
      await c.load();
      final before = c.user!.points;
      final repo = GamifiedIncidentRepository(_MemoryIncidents(), onAction: c.registerAction);
      await repo.add(Incident(
        id: 'x',
        type: IncidentType.calcada,
        position: const LatLng(41.61, 0.62),
        createdAt: DateTime.now(),
        authorId: 'me',
      ));
      expect(c.user!.points, before + 20 + 20 * 4 ~/ 10);
    });

    test('es poden editar i esborrar els comentaris propis', () async {
      final c = _controller(_MemoryIncidents());
      await c.load();
      final post = c.posts.first;
      final before = c.posts.first.commentCount;
      final mine = await c.addComment(post, 'Hola');
      final edited = await c.editComment(post, mine, 'Hola, veïns');
      expect(edited.body, 'Hola, veïns');
      expect(edited.edited, isTrue);

      await c.deleteComment(post, mine);
      final list = await c.comments(post);
      expect(list.any((x) => x.id == mine.id), isFalse);
      expect(c.posts.first.commentCount, before);
    });

    test("les incidències tenen resposta de l'Ajuntament i les recents surten fixades", () async {
      final incidents = _MemoryIncidents()
        ..items.add(Incident(
          id: 'mine-1',
          type: IncidentType.enllumenat,
          position: const LatLng(41.61, 0.62),
          createdAt: DateTime.now(),
          authorId: 'me',
        ));
      final c = _controller(incidents);
      await c.load();
      final mine = c.posts.firstWhere((p) => p.id == 'mine-1');
      expect(mine.stage, TicketStage.received, reason: 'resposta automàtica de rebuda');
      expect(c.posts.first.pinned, isTrue);
      final pinnedIdx = c.posts.lastIndexWhere((p) => p.pinned);
      expect(c.posts.take(pinnedIdx + 1).every((p) => p.pinned), isTrue);

      final official = await c.comments(c.posts.firstWhere((p) => p.id == 'seed-1'));
      expect(official.where((x) => x.official && x.pinned), isNotEmpty);
    });

    test('rànquing individual de tota Lleida', () async {
      final c = _controller(_MemoryIncidents());
      await c.load();
      expect(c.cityRanking.length, greaterThan(c.neighbourRanking.length));
      expect(c.cityPosition, isNotNull);
      expect(c.competitive, isTrue, reason: 'el mode competició ve activat per defecte');
    });
  });

  group('Passos', () {
    test('estalvi de caminar en lloc del cotxe', () {
      const s = WalkSavings(10000);
      expect(s.km, closeTo(7.5, 0.001));
      expect(s.co2Kg, closeTo(1.125, 0.001));
      expect(s.euros, closeTo(0.75, 0.001));
    });

    test('compta els passos del dia, sobreviu a un reinici i dona punts cada 2.000', () async {
      SharedPreferences.setMockInitialValues({});
      final source = StreamController<int>();
      var now = DateTime(2026, 11, 28, 10);
      var milestones = 0;
      final t = StepTracker(source: source.stream, clock: () => now, onMilestone: () async => milestones++);
      await t.start();

      Future<void> emit(int v) async {
        source.add(v);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      await emit(50000); // valor acumulat del sensor: és el zero d'avui
      expect(t.today, 0);
      expect(t.live, isTrue);
      await emit(52500);
      expect(t.today, 2500);
      expect(milestones, 1);

      await emit(300); // el mòbil s'ha reiniciat
      expect(t.today, 2800);

      now = DateTime(2026, 11, 29, 9);
      await emit(1000); // dia nou
      expect(t.today, 0);
      await emit(5000);
      expect(t.today, 4000);
      expect(t.month, 2800 + 4000);
      expect(milestones, 3);

      await source.close();
      t.dispose();
    });
  });

  group('QR, premis i Ajuntament', () {
    test('llegeix els QR de parades i comerços', () {
      final bus = QrPlace.parse(QrPlace.demoBus)!;
      expect(bus.action, CivicActionType.publicTransport);
      expect(bus.name, 'Parada Rambla Ferran');
      expect(QrPlace.parse(QrPlace.demoShop)!.action, CivicActionType.localShop);
      expect(QrPlace.parse('https://example.com'), isNull);
      expect(QrPlace.parse('lleida:altre:1'), isNull);
    });

    test('verificar amb QR dobla els punts base', () {
      final e = PointsEngine(random: _FixedRandom(0.99));
      final plain = e.reward(CivicActionType.publicTransport, streakDays: 0);
      final verified = e.reward(CivicActionType.publicTransport, streakDays: 0, verified: true);
      expect(verified.total, plain.total * 2);
    });

    test('bescanviar gasta punts però no fa baixar de nivell', () async {
      final c = _controller(_MemoryIncidents());
      await c.load();
      final points = c.user!.points;
      final cheap = (await c.availableRewards()).reduce((a, b) => a.cost < b.cost ? a : b);
      expect(c.balance, greaterThanOrEqualTo(cheap.cost));

      final voucher = await c.redeem(cheap);
      expect(voucher.qrData, startsWith('lleida:val:'));
      expect(c.balance, points - cheap.cost);
      expect((await c.myVouchers()).single.code, voucher.code);
      await c.load();
      expect(c.user!.points, points, reason: 'el nivell es calcula amb els punts guanyats');
    });

    test("l'Ajuntament respon i la incidència surt fixada amb la nova fase", () async {
      final incidents = _MemoryIncidents()
        ..items.add(Incident(
          id: 'mine',
          type: IncidentType.calcada,
          position: const LatLng(41.61, 0.62),
          createdAt: DateTime.now().subtract(const Duration(days: 10)),
          authorId: 'me',
        ));
      final c = _controller(incidents);
      await c.load();
      final post = (await c.allReports()).firstWhere((p) => p.id == 'mine');
      final before = c.user!.points;

      // Sense foto de prova no es pot donar per resolta.
      expect(() => c.respondAsCityHall(post, TicketStage.resolved, 'Ja està arreglat'), throwsArgumentError);

      final proof = Uint8List.fromList([1, 2, 3]);
      await c.respondAsCityHall(post, TicketStage.resolved, 'Ja està arreglat', photo: proof);

      final updated = (await c.allReports()).firstWhere((p) => p.id == 'mine');
      expect(updated.stage, TicketStage.resolved);
      expect(updated.pinned, isTrue);
      expect(updated.updates.length, 2, reason: "es manté l'acús de rebuda");
      expect(updated.updates.last.photo, proof);
      expect(c.user!.points, greaterThan(before), reason: 'incidència pròpia resolta');
    });
  });

  group('QR amb geolocalització', () {
    const rambla = LatLng(41.6146, 0.6205);
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('al lloc: vàlid; i el mateix QR no torna a comptar fins passat el temps', () async {
      var now = DateTime(2026, 11, 29, 10);
      final v = QrVerifier(locate: () async => rambla, clock: () => now);
      expect((await v.check(QrPlace.demoBus)).result, QrCheck.ok);
      expect((await v.check(QrPlace.demoBus)).result, QrCheck.alreadyUsed);
      now = now.add(const Duration(hours: 3));
      expect((await v.check(QrPlace.demoBus)).result, QrCheck.ok);
    });

    test('una foto del QR des de casa no serveix', () async {
      final v = QrVerifier(locate: () async => const LatLng(41.6310, 0.6215));
      final r = await v.check(QrPlace.demoBus);
      expect(r.result, QrCheck.tooFar);
      expect(r.distance, greaterThan(QrVerifier.maxDistance));
    });

    test('sense ubicació, codi equivocat i val', () async {
      final v = QrVerifier(locate: () async => null);
      expect((await v.check(QrPlace.demoShop)).result, QrCheck.noLocation);
      expect((await v.check(QrPlace.demoShop, expected: CivicActionType.publicTransport)).result,
          QrCheck.wrongCode);
      expect((await v.check('lleida:bus:inventat:Enlloc')).result, QrCheck.wrongCode);
      final val = await v.check('lleida:val:LL-123-456');
      expect(val.result, QrCheck.voucher);
      expect(val.voucherCode, 'LL-123-456');
    });
  });

  group('Barris al panell', () {
    test('creua barri de qui reporta i on reporta', () {
      final s = FlowStats(const [
        BarriFlow(from: 'Cappont', to: 'Cappont', count: 6),
        BarriFlow(from: 'Cappont', to: 'Centre Històric', count: 4),
        BarriFlow(from: 'Pardinyes', to: 'Centre Històric', count: 2),
      ]);
      expect(s.reportsIn('Centre Històric'), 6);
      expect(s.reportsBy('Cappont'), 10);
      expect(s.localShare('Cappont'), 0.6);
      expect(s.destinations('Cappont').single.key, 'Centre Històric');
      expect(s.leastReported().last, anyOf('Cappont', 'Centre Històric'));
      expect(s.reportsIn(s.leastReported().first), 0);
    });

    test('cada punt cau al barri més proper', () {
      expect(Barris.nearest(const LatLng(41.6072, 0.6325)), 'Cappont');
    });

    test('el controlador suma l\'històric i les incidències actuals', () async {
      SharedPreferences.setMockInitialValues({});
      final c = FeedController(DemoFeedRepository(incidents: _MemoryIncidents(), userId: Future.value('me')));
      await c.load();
      final stats = await c.barriFlows();
      expect(stats.reportsIn('Centre Històric'), greaterThan(0));
      c.boostBarri('Bordeta', BarriBoost.challenge);
      expect(c.boostedBarris['Bordeta'], contains(BarriBoost.challenge));
    });
  });
}
