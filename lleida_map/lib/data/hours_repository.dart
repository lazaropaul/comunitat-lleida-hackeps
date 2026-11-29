import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/opening_hours.dart';

/// Horari d'un comerç aportat per un usuari (pendent de validació).
class HoursSuggestion {
  const HoursSuggestion({
    required this.poiId,
    required this.hours,
    required this.authorId,
    required this.createdAt,
  });

  final String poiId;
  final OpeningHours hours;
  final String authorId;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'poi_id': poiId,
        'hours': hours.toJson(),
        'author_id': authorId,
        'created_at': createdAt.toUtc().toIso8601String(),
      };

  factory HoursSuggestion.fromJson(Map<String, dynamic> j) => HoursSuggestion(
        poiId: j['poi_id'] as String,
        hours: OpeningHours.fromJson(j['hours'] as Map<String, dynamic>),
        authorId: j['author_id'] as String? ?? '',
        createdAt: DateTime.parse(j['created_at'] as String).toLocal(),
      );

  /// L'aportació més recent de cada punt.
  static Map<String, HoursSuggestion> latestByPoi(Iterable<HoursSuggestion> all) {
    final out = <String, HoursSuggestion>{};
    for (final s in all) {
      final prev = out[s.poiId];
      if (prev == null || s.createdAt.isAfter(prev.createdAt)) out[s.poiId] = s;
    }
    return out;
  }
}

/// Contracte per als horaris aportats. Avui: [LocalHoursRepository].
/// Demà: el backend, amb el mateix format (HoursSuggestion.fromJson); allà
/// es podran validar (p. ej. quan diversos usuaris coincideixin).
abstract class HoursRepository {
  Future<List<HoursSuggestion>> fetchAll();
  Future<void> add(HoursSuggestion suggestion);
}

/// Desa les aportacions al dispositiu (provisional, fins al backend).
class LocalHoursRepository implements HoursRepository {
  static const _key = 'hours_suggestions';

  @override
  Future<List<HoursSuggestion>> fetchAll() async {
    final prefs = await SharedPreferences.getInstance();
    return [
      for (final s in prefs.getStringList(_key) ?? const <String>[])
        HoursSuggestion.fromJson(jsonDecode(s) as Map<String, dynamic>),
    ];
  }

  @override
  Future<void> add(HoursSuggestion suggestion) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? const <String>[];
    await prefs.setStringList(_key, [...raw, jsonEncode(suggestion.toJson())]);
  }
}
