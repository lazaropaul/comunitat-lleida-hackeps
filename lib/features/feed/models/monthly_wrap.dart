import 'civic_action.dart';

/// Resum mensual estil "Wrapped".
/// L'arquetip i la seva descripció els genera la IA al backend.
class MonthlyWrap {
  const MonthlyWrap({
    required this.monthLabel,
    required this.stats,
    required this.points,
    required this.kudosReceived,
    required this.longestStreak,
    required this.topCategory,
    required this.favouriteStop,
    required this.barri,
    required this.barriTopPercent,
    required this.archetype,
    required this.archetypeDescription,
  });

  final String monthLabel;
  final ActivityStats stats;
  final int points;
  final int kudosReceived;
  final int longestStreak;
  final ReportCategory topCategory;
  final String favouriteStop;
  final String barri;

  /// "Ets dins del X% més actiu del teu barri".
  final int barriTopPercent;

  final String archetype;
  final String archetypeDescription;

  factory MonthlyWrap.fromJson(Map<String, dynamic> json) => MonthlyWrap(
        monthLabel: json['monthLabel'] as String,
        stats: ActivityStats.fromJson(json['stats'] as Map<String, dynamic>),
        points: (json['points'] as num).toInt(),
        kudosReceived: (json['kudosReceived'] as num).toInt(),
        longestStreak: (json['longestStreak'] as num).toInt(),
        topCategory: ReportCategory.values.byName(json['topCategory'] as String),
        favouriteStop: json['favouriteStop'] as String,
        barri: json['barri'] as String,
        barriTopPercent: (json['barriTopPercent'] as num).toInt(),
        archetype: json['archetype'] as String,
        archetypeDescription: json['archetypeDescription'] as String,
      );

  Map<String, dynamic> toJson() => {
        'monthLabel': monthLabel,
        'stats': stats.toJson(),
        'points': points,
        'kudosReceived': kudosReceived,
        'longestStreak': longestStreak,
        'topCategory': topCategory.name,
        'favouriteStop': favouriteStop,
        'barri': barri,
        'barriTopPercent': barriTopPercent,
        'archetype': archetype,
        'archetypeDescription': archetypeDescription,
      };
}

/// Puntuació agregada d'un barri (rànquing col·lectiu, no individual).
class BarriScore {
  const BarriScore({required this.barri, required this.points, required this.activeNeighbours});

  final String barri;
  final int points;
  final int activeNeighbours;
}

/// Repte del dia (efecte Zeigarnik: deixa una tasca a mitges).
class DailyChallenge {
  const DailyChallenge({
    required this.title,
    required this.action,
    required this.goal,
    required this.progress,
    required this.rewardPoints,
  });

  final String title;
  final CivicActionType action;
  final int goal;
  final int progress;
  final int rewardPoints;

  bool get completed => progress >= goal;

  DailyChallenge withProgress(int value) => DailyChallenge(
        title: title,
        action: action,
        goal: goal,
        progress: value > goal ? goal : value,
        rewardPoints: rewardPoints,
      );
}
