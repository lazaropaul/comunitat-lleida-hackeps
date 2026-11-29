import '../../models/incident.dart';
import '../incident_repository.dart';

/// Les incidències del backend, tal com les ha de veure el mapa.
///
/// El mapa (lib/screens/map_screen.dart, que no es toca) crida, en mode
/// debug, `DemoIncidents.seedIfNeeded`, que pujaria 8 incidències d'exemple
/// ("demo-…") al backend. Aquest adaptador fa que no passi res:
///
/// - [add] d'una incidència d'exemple (`isDemo`) no l'envia i la retorna tal qual;
/// - [delete] d'un id d'exemple no fa res;
/// - [fetchAll] no en retorna mai cap.
///
/// Així el mapa només mostra les incidències del backend.
///
/// A més, el mapa es queda la incidència que ell mateix ha creat (amb un id
/// local `inc-…`) en lloc de la que retorna el backend. Aquí es recorda quin
/// id li ha donat el backend, perquè esborrar-la o votar-la des del mapa
/// vagi a la de debò.
///
/// Envolta el mateix ApiIncidentRepository que fa servir el feed, per
/// compartir-ne la memòria cau.
class MapIncidentAdapter implements IncidentRepository {
  MapIncidentAdapter(this._inner);

  final IncidentRepository _inner;

  /// Id local del mapa → id del backend.
  final _backendIds = <String, String>{};

  static bool _isDemoId(String id) => id.startsWith('demo-');

  String _resolve(String id) => _backendIds[id] ?? id;

  @override
  Future<List<Incident>> fetchAll() async =>
      [for (final i in await _inner.fetchAll()) if (!i.isDemo && !_isDemoId(i.id)) i];

  @override
  Future<Incident> add(Incident incident) async {
    if (incident.isDemo || _isDemoId(incident.id)) return incident; // ni s'envia ni es mostra
    final saved = await _inner.add(incident);
    if (saved.id != incident.id) _backendIds[incident.id] = saved.id;
    return saved;
  }

  @override
  Future<Incident> setVote(String incidentId, String userId, Vote? vote) =>
      _inner.setVote(_resolve(incidentId), userId, vote);

  @override
  Future<void> delete(String incidentId) async {
    if (_isDemoId(incidentId)) return;
    await _inner.delete(_resolve(incidentId));
    _backendIds.remove(incidentId);
  }
}
