import 'dart:math';

import '../models/civic_action.dart';

/// Resultat de premiar una acció.
class RewardResult {
  const RewardResult({
    required this.action,
    required this.basePoints,
    required this.streakBonus,
    required this.surpriseBonus,
  });

  final CivicActionType action;
  final int basePoints;
  final int streakBonus;

  /// Bonus aleatori (recompensa variable). 0 si no n'hi ha.
  final int surpriseBonus;

  int get total => basePoints + streakBonus + surpriseBonus;
  bool get isSurprise => surpriseBonus > 0;
}

/// Regles de punts. Resum del perquè de cada número a
/// docs/feed/psicologia-engagement.md.
class PointsEngine {
  PointsEngine({Random? random}) : _random = random ?? Random();

  final Random _random;

  static const Map<CivicActionType, int> basePoints = {
    CivicActionType.report: 20,
    CivicActionType.confirmReport: 5,
    CivicActionType.reportResolved: 30,
    CivicActionType.recycle: 10,
    CivicActionType.publicTransport: 8,
    CivicActionType.shareStats: 2,
  };

  /// Punts de benvinguda (efecte de progrés regalat).
  static const int welcomePoints = 25;

  /// Probabilitat de bonus sorpresa.
  static const double surpriseChance = 0.15;

  /// A partir de tantes accions al dia, els punts es redueixen a la meitat
  /// perquè no surti a compte fer spam.
  static const int dailySoftCap = 10;

  /// Màxim de dies de ratxa que compten per al bonus (+5% per dia, fins a +35%).
  static const int maxStreakDaysForBonus = 7;

  RewardResult reward(
    CivicActionType action, {
    required int streakDays,
    required int actionsToday,
  }) {
    var base = basePoints[action] ?? 0;
    if (actionsToday >= dailySoftCap) base = (base / 2).ceil();

    final streakFactor = min(streakDays, maxStreakDaysForBonus) * 0.05;
    final streakBonus = (base * streakFactor).round();

    // La sorpresa no s'aplica a accions trivials ni quan ja s'ha passat el límit.
    final canSurprise = action != CivicActionType.shareStats && actionsToday < dailySoftCap;
    final surprise = canSurprise && _random.nextDouble() < surpriseChance ? base : 0;

    return RewardResult(
      action: action,
      basePoints: base,
      streakBonus: streakBonus,
      surpriseBonus: surprise,
    );
  }
}

class Level {
  const Level(this.index, this.name, this.minPoints);

  final int index;
  final String name;
  final int minPoints;
}

class LevelProgress {
  const LevelProgress({required this.current, required this.next, required this.points});

  final Level current;
  final Level? next;
  final int points;

  bool get isMax => next == null;
  int get remaining => isMax ? 0 : next!.minPoints - points;

  /// Fracció (0..1) dins del nivell actual, per a la barra de progrés.
  double get fraction {
    if (isMax) return 1;
    final span = next!.minPoints - current.minPoints;
    return ((points - current.minPoints) / span).clamp(0.0, 1.0).toDouble();
  }
}

/// Nivells amb llindars creixents. Els primers són curts perquè
/// la primera pujada de nivell arribi aviat.
class Levels {
  static const List<Level> all = [
    Level(1, 'Veí nou', 0),
    Level(2, 'Col·laborador', 100),
    Level(3, 'Guardià del barri', 300),
    Level(4, 'Referent cívic', 700),
    Level(5, 'Llegenda de Lleida', 1500),
  ];

  static LevelProgress progressFor(int points) {
    var idx = 0;
    for (var i = 0; i < all.length; i++) {
      if (points >= all[i].minPoints) idx = i;
    }
    return LevelProgress(
      current: all[idx],
      next: idx + 1 < all.length ? all[idx + 1] : null,
      points: points,
    );
  }

  /// Retorna el nou nivell si [before] -> [after] creua un llindar.
  static Level? levelUp(int before, int after) {
    final a = progressFor(before).current;
    final b = progressFor(after).current;
    return b.index > a.index ? b : null;
  }
}
