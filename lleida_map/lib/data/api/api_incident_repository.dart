import '../../models/incident.dart';
import '../incident_repository.dart';
import 'api_client.dart';

/// Les incidències del mapa, al backend: totes les veu tothom.
///
/// | Mètode | API |
/// |---|---|
/// | [fetchAll] | `GET /reports/map?bbox=…` (cada punt ja és una incidència sencera) |
/// | [add] | `POST /reports`, i la foto a `POST /reports/{id}/photos` |
/// | [setVote] | `PUT /reports/{id}/vote` |
/// | [delete] | `DELETE /reports/{id}` |
///
/// Llegir no cal sessió; reportar, votar i esborrar sí (el backend sap qui
/// és l'usuari pel token, per això s'ignora el `userId` de [setVote]).
class ApiIncidentRepository implements IncidentRepository {
  ApiIncidentRepository(this._api);

  final ApiClient _api;

  /// El terme municipal de Lleida, com al backend (minLng,minLat,maxLng,maxLat).
  static const _lleidaBbox = '0.40,41.54,0.72,41.74';

  /// L'última versió de cada incidència, per tornar-la actualitzada en votar.
  final _known = <String, Incident>{};

  /// El feed demana la llista diverses vegades seguides en obrir-se: es
  /// reaprofita uns segons (i les peticions simultànies en comparteixen una).
  static const _fresh = Duration(seconds: 10);
  Future<List<String>>? _ids;
  DateTime _idsAt = DateTime(0);

  Incident _parse(Object? json) {
    final incident =
        Incident.fromApi(json! as Map<String, dynamic>, resolveUrl: _api.resolveUrl);
    return _known[incident.id] = incident;
  }

  @override
  Future<List<Incident>> fetchAll() async {
    if (_ids == null || DateTime.now().difference(_idsAt) > _fresh) {
      _idsAt = DateTime.now();
      _ids = _load();
    }
    final List<String> ids;
    try {
      ids = await _ids!;
    } catch (_) {
      _ids = null; // la propera vegada ho torna a provar
      rethrow;
    }
    // Amb els vots fets i sense les esborrades des de llavors.
    return [for (final id in ids) if (_known[id] case final incident?) incident];
  }

  Future<List<String>> _load() async {
    final body = await _api.get('/reports/map', query: {'bbox': _lleidaBbox}) as Map<String, dynamic>;
    return [for (final pin in body['pins'] as List) _parse(pin).id];
  }

  @override
  Future<Incident> add(Incident incident) async {
    final created = await _api.post('/reports', {
      'incident_type': incident.type.name,
      'latitude': incident.position.latitude,
      'longitude': incident.position.longitude,
      'poi_id': incident.poiId,
      if (incident.description.trim().isNotEmpty) 'description': incident.description.trim(),
    }) as Map<String, dynamic>;
    final id = created['id'] as String;
    _ids = null; // la llista ja no és completa
    if (incident.photo case final photo?) {
      try {
        await _api.upload('/reports/$id/photos', 'files', [(photo, 'foto.jpg')]);
        return _parse(await _api.get('/reports/$id')); // amb la URL de la foto
      } on ApiException {
        // La incidència ja està creada: millor sense foto que perdre-la.
      }
    }
    return _parse(created);
  }

  @override
  Future<Incident> setVote(String incidentId, String userId, Vote? vote) async {
    final state = await _api.put('/reports/$incidentId/vote', {'vote': vote?.apiName})
        as Map<String, dynamic>;
    final tally = VoteTally(
      support: state['like_count'] as int,
      noSupport: state['no_support_count'] as int,
      mine: Vote.fromApi(state['my_vote'] as String?),
    );
    final current = _known[incidentId] ?? _parse(await _api.get('/reports/$incidentId'));
    return _known[incidentId] = current.copyWith(tally: tally);
  }

  @override
  Future<void> delete(String incidentId) async {
    await _api.delete('/reports/$incidentId');
    _known.remove(incidentId);
  }
}
