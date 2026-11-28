/// Dades mínimes d'un autor per pintar-lo al feed.
class UserSummary {
  const UserSummary({
    required this.id,
    required this.name,
    required this.barri,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String barri;
  final String? avatarUrl;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p.isEmpty ? '' : p[0]).join().toUpperCase();
  }

  factory UserSummary.fromJson(Map<String, dynamic> json) => UserSummary(
        id: json['id'] as String,
        name: json['name'] as String,
        barri: json['barri'] as String,
        avatarUrl: json['avatarUrl'] as String?,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'barri': barri, 'avatarUrl': avatarUrl};
}

/// Perfil de l'usuari actual amb tot el que fa servir la gamificació.
class UserProfile {
  const UserProfile({
    required this.summary,
    required this.points,
    required this.streakDays,
    required this.streakFreezes,
    required this.actionsToday,
  });

  final UserSummary summary;
  final int points;

  /// Dies seguits amb almenys una acció cívica.
  final int streakDays;

  /// Protectors de ratxa disponibles (1 per setmana).
  final int streakFreezes;

  /// Accions fetes avui (per al rendiment decreixent de punts).
  final int actionsToday;

  UserProfile copyWith({
    int? points,
    int? streakDays,
    int? streakFreezes,
    int? actionsToday,
  }) =>
      UserProfile(
        summary: summary,
        points: points ?? this.points,
        streakDays: streakDays ?? this.streakDays,
        streakFreezes: streakFreezes ?? this.streakFreezes,
        actionsToday: actionsToday ?? this.actionsToday,
      );
}
