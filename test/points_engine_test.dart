import 'dart:math';

import 'package:comunitat_lleida/features/feed/feed.dart';
import 'package:flutter_test/flutter_test.dart';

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

void main() {
  group('PointsEngine', () {
    final noSurprise = PointsEngine(random: _FixedRandom(0.99));
    final alwaysSurprise = PointsEngine(random: _FixedRandom(0.0));

    test('dona els punts base sense ratxa', () {
      final r = noSurprise.reward(CivicActionType.report, streakDays: 0, actionsToday: 0);
      expect(r.basePoints, 20);
      expect(r.streakBonus, 0);
      expect(r.total, 20);
    });

    test('la ratxa suma fins a un màxim de 7 dies', () {
      final r7 = noSurprise.reward(CivicActionType.recycle, streakDays: 7, actionsToday: 0);
      final r30 = noSurprise.reward(CivicActionType.recycle, streakDays: 30, actionsToday: 0);
      expect(r7.streakBonus, 4); // 10 * 0.35 = 3.5 -> 4
      expect(r30.streakBonus, r7.streakBonus);
    });

    test('el bonus sorpresa duplica la base', () {
      final r = alwaysSurprise.reward(CivicActionType.recycle, streakDays: 0, actionsToday: 0);
      expect(r.isSurprise, isTrue);
      expect(r.total, 20);
    });

    test('passat el límit diari, la meitat de punts i sense sorpresa', () {
      final r = alwaysSurprise.reward(
        CivicActionType.report,
        streakDays: 0,
        actionsToday: PointsEngine.dailySoftCap,
      );
      expect(r.basePoints, 10);
      expect(r.isSurprise, isFalse);
    });
  });

  group('Levels', () {
    test('calcula nivell i progrés', () {
      final p = Levels.progressFor(200);
      expect(p.current.name, 'Col·laborador');
      expect(p.remaining, 100);
      expect(p.fraction, closeTo(0.5, 0.001));
    });

    test('detecta la pujada de nivell', () {
      expect(Levels.levelUp(90, 110)?.index, 2);
      expect(Levels.levelUp(110, 120), isNull);
    });

    test('nivell màxim', () {
      final p = Levels.progressFor(99999);
      expect(p.isMax, isTrue);
      expect(p.fraction, 1);
    });
  });

  group('FeedController', () {
    test('confirmar una incidència suma punts i avança el repte', () async {
      final c = FeedController(MockFeedRepository(), engine: PointsEngine(random: _FixedRandom(0.99)));
      await c.load();
      final before = c.user!.points;
      final report = c.posts.firstWhere((p) => p.kind == PostKind.report && !p.confirmedByMe);

      await c.confirmReport(report);

      expect(c.posts.firstWhere((p) => p.id == report.id).confirmedByMe, isTrue);
      expect(c.user!.points, greaterThan(before));
      expect(c.challenge!.progress, 1);
      expect(c.rewards.value, isNotNull);
    });

    test('no es pot confirmar dues vegades', () async {
      final c = FeedController(MockFeedRepository(), engine: PointsEngine(random: _FixedRandom(0.99)));
      await c.load();
      final report = c.posts.firstWhere((p) => p.kind == PostKind.report);
      await c.confirmReport(report);
      final points = c.user!.points;

      await c.confirmReport(c.posts.firstWhere((p) => p.id == report.id));
      expect(c.user!.points, points);
    });
  });
}
