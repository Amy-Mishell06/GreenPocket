import 'dart:math' as math;

/// Punto geográfico simple (Dart puro, sin depender de geolocator).
class GeoPoint {
  final double latitude;
  final double longitude;

  const GeoPoint(this.latitude, this.longitude);
}

class GeoUtils {
  GeoUtils._();

  static const double _earthRadiusMeters = 6371000;

  /// Distancia en metros entre dos puntos (fórmula de Haversine).
  static double distanceMeters(GeoPoint a, GeoPoint b) {
    final dLat = _toRad(b.latitude - a.latitude);
    final dLng = _toRad(b.longitude - a.longitude);
    final lat1 = _toRad(a.latitude);
    final lat2 = _toRad(b.latitude);

    final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) * math.cos(lat2) * math.sin(dLng / 2) * math.sin(dLng / 2);
    return 2 * _earthRadiusMeters * math.asin(math.min(1, math.sqrt(h)));
  }

  /// Centro promedio de varios puntos (suficiente para radios de ~100 m).
  static GeoPoint centroid(List<GeoPoint> points) {
    final lat = points.map((p) => p.latitude).reduce((a, b) => a + b) / points.length;
    final lng = points.map((p) => p.longitude).reduce((a, b) => a + b) / points.length;
    return GeoPoint(lat, lng);
  }

  static double _toRad(double deg) => deg * math.pi / 180;
}