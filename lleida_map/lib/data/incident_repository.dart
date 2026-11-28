import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/incident.dart';

/// Contrato para las incidencias: [LocalIncidentRepository] (en el dispositivo)
/// o ApiIncidentRepository (el backend, si hay API_BASE_URL; ver main.dart).
abstract class IncidentRepository {
  Future<List<Incident>> fetchAll();

  /// Guarda una incidencia nueva y la devuelve tal como ha quedado (el
  /// backend le da su propio id y la URL de la foto).
  Future<Incident> add(Incident incident);

  /// Guarda el voto de [userId] (null = retirarlo). Un usuario solo puede
  /// tener un voto: el nuevo sustituye al anterior. Devuelve la incidencia
  /// actualizada.
  Future<Incident> setVote(String incidentId, String userId, Vote? vote);

  /// Borra una incidencia. Que solo pueda hacerlo su autor lo comprueba la
  /// app ahora y deberá comprobarlo también el backend.
  Future<void> delete(String incidentId);
}

/// Guarda las incidencias en el dispositivo (provisional, hasta el backend).
/// Las fotos van dentro, en base64: en web el espacio es de unos 5 MB,
/// suficiente para una demo pero no para uso real.
class LocalIncidentRepository implements IncidentRepository {
  static const _key = 'incidents';

  Future<List<Incident>> _read(SharedPreferences prefs) async => [
        for (final s in prefs.getStringList(_key) ?? const <String>[])
          Incident.fromJson(jsonDecode(s) as Map<String, dynamic>),
      ];

  Future<void> _write(SharedPreferences prefs, List<Incident> all) =>
      prefs.setStringList(_key, [for (final i in all) jsonEncode(i.toJson())]);

  @override
  Future<List<Incident>> fetchAll() async => _read(await SharedPreferences.getInstance());

  @override
  Future<Incident> add(Incident incident) async {
    final prefs = await SharedPreferences.getInstance();
    await _write(prefs, [...await _read(prefs), incident]);
    return incident;
  }

  @override
  Future<Incident> setVote(String incidentId, String userId, Vote? vote) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await _read(prefs);
    final idx = all.indexWhere((i) => i.id == incidentId);
    if (idx < 0) throw StateError('Incidència no trobada');
    final supporters = {...all[idx].supporters}..remove(userId);
    final rejecters = {...all[idx].rejecters}..remove(userId);
    if (vote == Vote.suport) supporters.add(userId);
    if (vote == Vote.noSuport) rejecters.add(userId);
    final updated =
        all[idx].copyWith(supporters: supporters.toList(), rejecters: rejecters.toList());
    all[idx] = updated;
    await _write(prefs, all);
    return updated;
  }

  @override
  Future<void> delete(String incidentId) async {
    final prefs = await SharedPreferences.getInstance();
    await _write(prefs, (await _read(prefs)).where((i) => i.id != incidentId).toList());
  }
}
