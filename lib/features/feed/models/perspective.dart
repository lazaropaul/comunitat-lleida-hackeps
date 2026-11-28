import 'package:flutter/material.dart';

/// Perfils de ciutadania que demana el repte. Cada incidència mostra
/// com afecta a cadascun (valoració generada per la IA al backend).
enum CitizenProfile {
  neighbour('Veïnat', Icons.home_outlined),
  youth('Jovent', Icons.skateboarding),
  shopkeeper('Comerç', Icons.storefront_outlined),
  nightWoman('Dona que hi passa de nit', Icons.nightlight_outlined),
  elderly('Gent gran i mobilitat reduïda', Icons.accessible);

  const CitizenProfile(this.label, this.icon);
  final String label;
  final IconData icon;

  static CitizenProfile fromName(String name) =>
      CitizenProfile.values.firstWhere((p) => p.name == name);
}

/// Impacte d'una situació sobre un perfil.
/// [score] va de -2 (molt negatiu) a +2 (molt positiu).
class PerspectiveImpact {
  const PerspectiveImpact({
    required this.profile,
    required this.score,
    required this.comment,
  });

  final CitizenProfile profile;
  final int score;
  final String comment;

  factory PerspectiveImpact.fromJson(Map<String, dynamic> json) =>
      PerspectiveImpact(
        profile: CitizenProfile.fromName(json['profile'] as String),
        score: _clampScore((json['score'] as num).toInt()),
        comment: json['comment'] as String? ?? '',
      );

  Map<String, dynamic> toJson() =>
      {'profile': profile.name, 'score': score, 'comment': comment};

  static int _clampScore(int v) => v < -2 ? -2 : (v > 2 ? 2 : v);
}
