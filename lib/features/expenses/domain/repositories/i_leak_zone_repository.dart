import '../../../../core/utils/geo_utils.dart';
import '../entities/leak_zone.dart';

abstract class ILeakZoneRepository {
  Stream<List<LeakZone>> watchZones();

  Future<List<LeakZone>> getZones();

  /// Crea una zona nueva centrada en [center] y la devuelve.
  Future<LeakZone> createZone(GeoPoint center, int hitCount);

  /// Suma un gasto más a una zona existente.
  Future<LeakZone> registerHit(LeakZone zone);
}