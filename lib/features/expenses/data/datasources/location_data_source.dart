import 'package:geolocator/geolocator.dart';

import '../../../../core/utils/geo_utils.dart';

/// GPS para etiquetar gastos y detectar Zonas de Fuga (Innovación 3).
class LocationDataSource {
  /// Ubicación actual o null si no hay permiso / GPS apagado / tarda mucho.
  /// Nunca lanza excepción: guardar un gasto no debe depender del GPS.
  Future<GeoPoint?> currentPoint() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return GeoPoint(position.latitude, position.longitude);
    } catch (_) {
      try {
        final last = await Geolocator.getLastKnownPosition();
        return last == null ? null : GeoPoint(last.latitude, last.longitude);
      } catch (_) {
        return null;
      }
    }
  }
}