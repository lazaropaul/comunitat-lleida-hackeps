import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationStatus { ok, serviceDisabled, denied, deniedForever }

/// Envuelve geolocator: permisos + stream de posiciones del usuario.
/// También servirá para validar que el usuario está cerca de un punto
/// (p. ej. al reportar una incidencia o al reciclar).
class LocationService {
  static const _settings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 5, // metros: no emitir por cambios menores
  );

  /// Comprueba que el GPS está activo y que hay permiso.
  /// Con [request] = true se le pide permiso al usuario si aún no lo dio.
  Future<LocationStatus> ensurePermission({bool request = true}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationStatus.serviceDisabled;
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied && request) {
      p = await Geolocator.requestPermission();
    }
    return switch (p) {
      LocationPermission.always || LocationPermission.whileInUse => LocationStatus.ok,
      LocationPermission.deniedForever => LocationStatus.deniedForever,
      _ => LocationStatus.denied,
    };
  }

  Stream<LatLng> positions() => Geolocator.getPositionStream(locationSettings: _settings)
      .map((p) => LatLng(p.latitude, p.longitude));

  /// Abre los ajustes adecuados según el problema.
  Future<bool> openSettings(LocationStatus status) => status == LocationStatus.serviceDisabled
      ? Geolocator.openLocationSettings()
      : Geolocator.openAppSettings();
}
