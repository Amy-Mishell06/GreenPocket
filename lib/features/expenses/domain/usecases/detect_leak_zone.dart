import '../../../../core/constants/traffic_thresholds.dart';
import '../../../../core/utils/geo_utils.dart';
import '../entities/leak_zone.dart';

/// Qué hacer con una ubicación tras guardar un gasto que rompió el margen.
sealed class LeakZoneDecision {
  const LeakZoneDecision();
}

/// No pasa nada (aún no hay suficientes gastos en este radio).
class NoLeakZone extends LeakZoneDecision {
  const NoLeakZone();
}

/// El gasto cayó dentro de una zona que ya existía.
class HitExistingZone extends LeakZoneDecision {
  final LeakZone zone;
  const HitExistingZone(this.zone);
}

/// Se juntaron suficientes gastos: hay que crear una zona nueva.
class CreateLeakZone extends LeakZoneDecision {
  final GeoPoint center;
  final int hits;
  const CreateLeakZone(this.center, this.hits);
}

/// Regla de Zonas de Fuga: si el usuario rompe su margen
/// [TrafficThresholds.leakZoneMinHits] veces dentro de ~100 m,
/// esa ubicación se marca como Zona de Fuga.
class DetectLeakZone {
  const DetectLeakZone();

  /// [point]: ubicación del gasto nuevo (que rompió el margen).
  /// [previousBreakers]: ubicaciones de gastos ANTERIORES que rompieron el margen.
  /// [zones]: zonas ya existentes.
  LeakZoneDecision call({
    required GeoPoint point,
    required List<GeoPoint> previousBreakers,
    required List<LeakZone> zones,
  }) {
    for (final zone in zones) {
      if (zone.contains(point)) return HitExistingZone(zone);
    }

    const radius = TrafficThresholds.leakZoneRadiusMeters;
    final nearby = previousBreakers
        .where((p) => GeoUtils.distanceMeters(p, point) <= radius)
        .toList();

    final hits = nearby.length + 1; // + el gasto actual
    if (hits < TrafficThresholds.leakZoneMinHits) return const NoLeakZone();

    return CreateLeakZone(GeoUtils.centroid([...nearby, point]), hits);
  }
}

/// Desde cuándo cuentan los gastos y las zonas (A2): el inicio del ciclo
/// actual, pero nunca más de [TrafficThresholds.leakZoneMaxAge] atrás.
/// Así un ciclo nuevo no arrastra las zonas del anterior.
class LeakZoneWindow {
  const LeakZoneWindow();

  DateTime call({required DateTime cycleStart, required DateTime now}) {
    final start = DateTime(cycleStart.year, cycleStart.month, cycleStart.day);
    final maxAge = now.subtract(TrafficThresholds.leakZoneMaxAge);
    return start.isAfter(maxAge) ? start : maxAge;
  }
}

/// Para la alerta preventiva: ¿el usuario está dentro de alguna zona?
class FindLeakZoneAt {
  const FindLeakZoneAt();

  LeakZone? call(GeoPoint point, List<LeakZone> zones) {
    for (final zone in zones) {
      if (zone.contains(point)) return zone;
    }
    return null;
  }
}
