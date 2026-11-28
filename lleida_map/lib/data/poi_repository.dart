import '../models/poi.dart';

/// Contrato de la fuente de datos del mapa.
/// Hoy: [OverpassPoiRepository]. Mañana: un repositorio que lea del backend
/// de TigerData devolviendo el mismo formato (ver Poi.fromJson).
abstract class PoiRepository {
  Future<List<Poi>> fetchAll();

  /// Guarda un punto añadido por un usuario.
  Future<void> add(Poi poi);
}
