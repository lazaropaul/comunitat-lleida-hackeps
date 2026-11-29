import '../../../data/incident_repository.dart';
import '../../../models/incident.dart';
import '../models/civic_action.dart';

/// Embolcalla el repositori d'incidències del mapa i avisa el feed quan
/// l'usuari reporta o confirma una incidència, per donar-li punts.
/// Així el mapa no ha de saber res de la gamificació.
///
/// Amb backend, aquests punts els dona el servidor sol en crear la incidència
/// o el vot: [onAction] (FeedController.registerAction) no envia res, només
/// llegeix què ha donat (`GET /me/actions`) per mostrar-ho. Així no es compten dues vegades.
class GamifiedIncidentRepository implements IncidentRepository {
  GamifiedIncidentRepository(this._inner, {required this.onAction});

  final IncidentRepository _inner;
  final Future<void> Function(CivicActionType action) onAction;

  @override
  Future<List<Incident>> fetchAll() => _inner.fetchAll();

  @override
  Future<Incident> add(Incident incident) async {
    final saved = await _inner.add(incident);
    // Les incidències d'exemple del mapa no donen punts.
    if (!incident.isDemo) await onAction(CivicActionType.report);
    return saved;
  }

  @override
  Future<Incident> setVote(String incidentId, String userId, Vote? vote) async {
    final updated = await _inner.setVote(incidentId, userId, vote);
    // Només "hi dono suport" suma punts: és confirmar que el problema hi és.
    if (vote == Vote.suport) await onAction(CivicActionType.confirmReport);
    return updated;
  }

  @override
  Future<void> delete(String incidentId) => _inner.delete(incidentId);
}
