import '../../../models/incident.dart';
import 'civic_action.dart';
import 'user_profile.dart';

/// Resum mensual estil "Wrapped".
/// L'arquetip i la seva descripció els genera la IA al backend.
class MonthlyWrap {
  const MonthlyWrap({
    required this.month,
    required this.stats,
    required this.points,
    required this.kudosReceived,
    required this.longestStreak,
    required this.topCategory,
    required this.favouriteStop,
    required this.neighborhood,
    required this.topPercent,
    required this.archetype,
    required this.archetypeDescription,
  });

  /// Primer dia del mes.
  final DateTime month;
  final ActivityStats stats;
  final int points;
  final int kudosReceived;
  final int longestStreak;
  final IncidentType topCategory;
  final String favouriteStop;
  final String neighborhood;

  /// "Ets dins del X% més actiu del teu barri".
  final int topPercent;

  final String archetype;
  final String archetypeDescription;

  factory MonthlyWrap.fromJson(Map<String, dynamic> json) => MonthlyWrap(
        month: DateTime.parse(json['month'] as String),
        stats: ActivityStats.fromJson(json['stats'] as Map<String, dynamic>),
        points: (json['points'] as num).toInt(),
        kudosReceived: (json['kudos_received'] as num).toInt(),
        longestStreak: (json['longest_streak'] as num).toInt(),
        // Un tipus que aquesta versió de l'app no coneix surt com a "altres".
        topCategory: IncidentType.values.asNameMap()[json['top_category']] ?? IncidentType.altres,
        favouriteStop: json['favourite_stop'] as String,
        neighborhood: json['neighborhood'] as String,
        topPercent: (json['top_percent'] as num).toInt(),
        archetype: json['archetype'] as String,
        archetypeDescription: json['archetype_description'] as String,
      );
}

/// Puntuació agregada d'un barri.
class BarriScore {
  const BarriScore({required this.neighborhood, required this.points, required this.activeNeighbours});

  final String neighborhood;
  final int points;
  final int activeNeighbours;
}

/// Posició d'un veí al rànquing del seu barri.
class NeighbourScore {
  const NeighbourScore({required this.user, required this.points, required this.position});

  final UserSummary user;
  final int points;
  final int position;
}

/// Repte del dia (deixa una tasca a mitges perquè tornis).
class DailyChallenge {
  const DailyChallenge({
    required this.action,
    required this.goal,
    required this.progress,
    required this.rewardPoints,
  });

  final CivicActionType action;
  final int goal;
  final int progress;
  final int rewardPoints;

  bool get completed => progress >= goal;

  DailyChallenge withProgress(int value) => DailyChallenge(
        action: action,
        goal: goal,
        progress: value > goal ? goal : value,
        rewardPoints: rewardPoints,
      );
}
