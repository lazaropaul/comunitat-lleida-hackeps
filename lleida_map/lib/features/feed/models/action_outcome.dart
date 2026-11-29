import '../gamification/points_engine.dart';
import 'civic_action.dart';
import 'qr_place.dart';

/// Noms de les accions a l'API: els de [CivicActionType] en snake_case.
extension CivicActionApi on CivicActionType {
  String get apiName => switch (this) {
        CivicActionType.report => 'report',
        CivicActionType.confirmReport => 'confirm_report',
        CivicActionType.reportResolved => 'report_resolved',
        CivicActionType.recycle => 'recycle',
        CivicActionType.publicTransport => 'public_transport',
        CivicActionType.walk => 'walk',
        CivicActionType.localShop => 'local_shop',
        CivicActionType.shareStats => 'share_stats',
      };

  /// Les que el servidor dona sol quan passen (no es poden enviar a `POST /actions`).
  bool get isAutomatic => switch (this) {
        CivicActionType.report || CivicActionType.confirmReport || CivicActionType.reportResolved => true,
        _ => false,
      };

  /// Null si és una acció que aquesta versió de l'app no coneix.
  static CivicActionType? fromApi(String? name) {
    for (final a in CivicActionType.values) {
      if (a.apiName == name) return a;
    }
    return null;
  }
}

/// El que ha donat una acció: el detall dels punts i els totals de després.
/// Amb backend és el seu `ActionResult`; sense, el calcula DemoFeedRepository.
class ActionOutcome {
  const ActionOutcome({
    required this.reward,
    required this.total,
    required this.points,
    required this.balance,
    required this.level,
    required this.streakDays,
    required this.occurredAt,
    this.challengeBonus = 0,
    this.verified = false,
    this.place,
  });

  /// `ActionResult` de l'API. Null si l'acció és desconeguda.
  static ActionOutcome? fromJson(Map<String, dynamic> json) {
    final action = CivicActionApi.fromApi(json['action'] as String?);
    if (action == null) return null;
    int n(String key) => (json[key] as num?)?.toInt() ?? 0;
    final place = json['place'];
    return ActionOutcome(
      reward: RewardResult(
        action: action,
        basePoints: n('base_points'),
        streakBonus: n('streak_bonus'),
        surpriseBonus: n('surprise_bonus'),
        verifiedBonus: n('verified_bonus'),
      ),
      challengeBonus: n('challenge_bonus'),
      total: n('total'),
      verified: json['verified'] as bool? ?? false,
      place: place is Map<String, dynamic> ? QrPlace.fromJson(place) : null,
      occurredAt: DateTime.parse(json['occurred_at'] as String),
      points: n('points'),
      balance: n('balance'),
      level: n('level'),
      streakDays: n('streak_days'),
    );
  }

  /// Base, ratxa, sorpresa i QR.
  final RewardResult reward;

  /// Punts extra per haver completat el repte del dia amb aquesta acció.
  final int challengeBonus;

  /// Tot el que ha donat l'acció, repte inclòs.
  final int total;

  final bool verified;

  /// La parada o el comerç del QR, amb el nom que diu el servidor.
  final QrPlace? place;

  final DateTime occurredAt;

  // Els totals després de l'acció.
  final int points;
  final int balance;
  final int level;
  final int streakDays;

  CivicActionType get action => reward.action;

  /// Punts guanyats abans d'aquesta acció (per saber si s'ha pujat de nivell).
  int get pointsBefore => points - total;
}

/// Punts, saldo i ratxa de l'usuari (`GET /me/points`).
class PointsStatus {
  const PointsStatus({
    required this.points,
    required this.balance,
    required this.level,
    required this.streakDays,
    required this.streakFreezes,
    required this.actionsToday,
    this.nextLevelPoints,
  });

  /// Sense sessió o sense acabar el registre.
  static const zero =
      PointsStatus(points: 0, balance: 0, level: 1, streakDays: 0, streakFreezes: 0, actionsToday: 0);

  factory PointsStatus.fromJson(Map<String, dynamic> json) {
    int n(String key) => (json[key] as num?)?.toInt() ?? 0;
    return PointsStatus(
      points: n('points'),
      balance: n('balance'),
      level: n('level'),
      nextLevelPoints: (json['next_level_points'] as num?)?.toInt(),
      streakDays: n('streak_days'),
      streakFreezes: n('streak_freezes'),
      actionsToday: n('actions_today'),
    );
  }

  /// Tot el que s'ha guanyat (per al nivell).
  final int points;

  /// El que es pot gastar: [points] menys el que han costat els vals.
  final int balance;
  final int level;

  /// Null al nivell màxim.
  final int? nextLevelPoints;
  final int streakDays;
  final int streakFreezes;
  final int actionsToday;
}
