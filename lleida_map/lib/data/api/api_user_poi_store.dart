import 'package:flutter/foundation.dart';

import '../../models/poi.dart';
import '../user_poi_repository.dart';
import 'api_client.dart';

/// Els contenidors que han afegit els ciutadans, al backend: els veu tothom.
///
/// | Mètode | API |
/// |---|---|
/// | [load] | `GET /pois?bbox=…` (el terme de Lleida) |
/// | [add] | `POST /pois` amb `{id, layer, lat, lon, name, tags}` |
///
/// El mapa (CombinedPoiRepository, a user_poi_repository.dart) demana un
/// [LocalUserPoiStore]; aquesta subclasse en canvia el magatzem del
/// dispositiu pel backend sense tocar el mapa. Llegir no cal sessió; afegir
/// sí (errors: 422 `location_outside_lleida`, 409 `poi_exists`,
/// 429 `daily_limit_reached`, com a [ApiException]).
class ApiUserPoiStore extends LocalUserPoiStore {
  ApiUserPoiStore(this._api);

  final ApiClient _api;

  /// El terme municipal de Lleida, com a ApiIncidentRepository (minLng,minLat,maxLng,maxLat).
  static const lleidaBbox = '0.40,41.54,0.72,41.74';

  @override
  Future<List<Poi>> load() async {
    final Map<String, dynamic> body;
    try {
      body = await _api.get('/pois', query: {'bbox': lleidaBbox}) as Map<String, dynamic>;
    } on ApiException catch (e) {
      // Un backend anterior a `/pois`: el mapa mostra igualment els contenidors d'OSM.
      if (e.statusCode == 404) return const [];
      rethrow;
    }
    return [
      for (final item in body['items'] as List? ?? const [])
        if (_parse(item) case final poi?) poi,
    ];
  }

  /// Un punt que aquesta versió no entén (una capa nova…) se salta, en lloc
  /// de deixar el mapa sense contenidors.
  static Poi? _parse(Object? item) {
    try {
      final j = item! as Map<String, dynamic>;
      final tags = <String, String>{
        for (final MapEntry(:key, :value) in (j['tags'] as Map? ?? const {}).entries)
          if (value != null) '$key': '$value',
      };
      // Tots els del backend els ha afegit algú des de l'app (pendents de validació).
      tags.putIfAbsent('source', () => 'user');
      return Poi.fromJson({...j, 'tags': tags});
    } catch (e) {
      debugPrint('GET /pois: punt ignorat ($e)');
      return null;
    }
  }

  @override
  Future<void> add(Poi poi) async {
    final json = poi.toJson();
    await _api.post('/pois', {
      for (final key in const ['id', 'layer', 'lat', 'lon', 'name', 'tags']) key: json[key],
    });
  }
}
