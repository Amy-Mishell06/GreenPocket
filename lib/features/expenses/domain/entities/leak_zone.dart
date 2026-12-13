import '../../../../core/utils/geo_utils.dart';

/// Ubicación donde el usuario rompe su margen repetidamente.
class LeakZone {
  final String id;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final int hitCount;
  final DateTime lastHitAt;

  const LeakZone({
    required this.id,
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.hitCount,
    required this.lastHitAt,
  });

  GeoPoint get center => GeoPoint(latitude, longitude);

  bool contains(GeoPoint point) =>
      GeoUtils.distanceMeters(center, point) <= radiusMeters;
}