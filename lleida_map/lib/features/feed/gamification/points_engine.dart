import 'dart:math';

import '../models/civic_action.dart';

/// Resultat de premiar una acció.
class RewardResult {
  const RewardResult({
    required this.action,
    required this.basePoints,
    required this.streakBonus,
    required this.surpriseBonus,
    this.verifiedBonus = 0,
  });

  final CivicActionType action;
  final int basePoints;
  final int streakBonus;

  /// Bonus aleatori (recompensa variable). 0 si no n'hi ha.
  final int surpriseBonus;

  /// Punts extra per haver verificat l'acció amb el QR de la parada o del comerç.
  final int verifiedBonus;

  int get total => basePoints + streakBonus + surpriseBonus + verifiedBonus;
  bool get isSurprise => surpriseBonus > 0;
}

/// Regles de punts. El perquè de cada mecanisme és a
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
    // Cada 2.000 passos (StepTracker.milestoneSteps).
    CivicActionType.walk: 5,
    CivicActionType.localShop: 12,
    CivicActionType.shareStats: 5,
  };

  /// Punts de benvinguda: la barra de nivell mai comença buida.
  static const int welcomePoints = 25;

  /// Probabilitat de bonus sorpresa (x2, x3 o x5).
  static const double surpriseChance = 0.2;

  /// +10% per cada dia de ratxa, fins a +100% (10 dies).
  static const int maxStreakDaysForBonus = 10;

  /// Verificar amb QR dobla els punts base: costa més i és més fiable.
  RewardResult reward(CivicActionType action, {required int streakDays, bool verified = false}) {
    final base = basePoints[action] ?? 0;
    final streakFactor = min(streakDays, maxStreakDaysForBonus) * 0.10;
    final streakBonus = (base * streakFactor).round();

    var surprise = 0;
    if (_random.nextDouble() < surpriseChance) {
      // Multiplicador variable: la majoria de cops x2, de tant en tant x5.
      final roll = _random.nextDouble();
      final multiplier = roll < 0.7 ? 2 : (roll < 0.95 ? 3 : 5);
      surprise = base * (multiplier - 1);
    }

    return RewardResult(
      action: action,
      basePoints: base,
      streakBonus: streakBonus,
      surpriseBonus: surprise,
      verifiedBonus: verified ? base : 0,
    );
  }
}

class Level {
  const Level(this.index, this.minPoints);

  /// 1..5. El nom es tradueix a la UI (levelName).
  final int index;
  final int minPoints;
}

class LevelProgress {
  const LevelProgress({required this.current, required this.next, required this.points});

  final Level current;
  final Level? next;
  final int points;

  bool get isMax => next == null;
  int get remaining => isMax ? 0 : next!.minPoints - points;

  double get fraction {
    if (isMax) return 1;
    final span = next!.minPoints - current.minPoints;
    return ((points - current.minPoints) / span).clamp(0.0, 1.0).toDouble();
  }
}

/// Nivells amb llindars creixents. Els primers són curts perquè
/// la primera pujada arribi aviat.
class Levels {
  static const List<Level> all = [
    Level(1, 0),
    Level(2, 100),
    Level(3, 300),
    Level(4, 700),
    Level(5, 1500),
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
