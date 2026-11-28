import 'package:flutter/material.dart';

/// Perfils de ciutadania. Cada incidència mostra com afecta a cadascun
/// (valoració generada per la IA al backend).
enum CitizenProfile {
  neighbour(Icons.home_outlined),
  youth(Icons.skateboarding),
  shopkeeper(Icons.storefront_outlined),
  nightWoman(Icons.nightlight_outlined),
  elderly(Icons.accessible);

  const CitizenProfile(this.icon);
  final IconData icon;

  static CitizenProfile fromApi(String value) => switch (value) {
        'night_woman' => CitizenProfile.nightWoman,
        _ => CitizenProfile.values.firstWhere((p) => p.name == value,
            orElse: () => CitizenProfile.neighbour),
      };
}

/// Impacte d'una situació sobre un perfil. [score] va de -2 a +2.
class PerspectiveImpact {
  const PerspectiveImpact({required this.profile, required this.score, required this.comment});

  final CitizenProfile profile;
  final int score;
  final String comment;

  factory PerspectiveImpact.fromJson(Map<String, dynamic> json) => PerspectiveImpact(
        profile: CitizenProfile.fromApi(json['profile'] as String),
        score: _clamp((json['score'] as num).toInt()),
        comment: json['comment'] as String? ?? '',
      );

  static int _clamp(int v) => v < -2 ? -2 : (v > 2 ? 2 : v);
}
