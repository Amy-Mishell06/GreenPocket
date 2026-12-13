import '../../../../core/database/app_database.dart';
import '../../domain/entities/leak_zone.dart';

extension LeakZoneRowMapper on LeakZoneRow {
  LeakZone toEntity() => LeakZone(
        id: id,
        latitude: latitude,
        longitude: longitude,
        radiusMeters: radiusMeters,
        hitCount: hitCount,
        lastHitAt: lastHitAt,
      );
}