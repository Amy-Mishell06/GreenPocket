import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/utils/geo_utils.dart';
import 'package:green_pocket/features/expenses/domain/entities/leak_zone.dart';
import 'package:green_pocket/features/expenses/domain/usecases/detect_leak_zone.dart';

void main() {
  const detect = DetectLeakZone();
  // EPN, Quito (aprox.) y puntos a pocos metros.
  const epn = GeoPoint(-0.2105, -78.4887);
  const near = GeoPoint(-0.2106, -78.4888); // ~15 m
  const far = GeoPoint(-0.2200, -78.4887); // ~1 km

  test('distancia Haversine razonable', () {
    expect(GeoUtils.distanceMeters(epn, near), lessThan(30));
    expect(GeoUtils.distanceMeters(epn, far), greaterThan(900));
  });

  test('con menos de 3 gastos no crea zona', () {
    final d = detect(point: epn, previousBreakers: [near], zones: const []);
    expect(d, isA<NoLeakZone>());
  });

  test('con 3 gastos en el mismo radio crea zona', () {
    final d = detect(point: epn, previousBreakers: [near, near, far], zones: const []);
    expect(d, isA<CreateLeakZone>());
    expect((d as CreateLeakZone).hits, 3);
  });

  test('si ya existe una zona, suma un golpe', () {
    final zone = LeakZone(
      id: 'z1',
      latitude: epn.latitude,
      longitude: epn.longitude,
      radiusMeters: 100,
      hitCount: 3,
      lastHitAt: DateTime(2026, 12, 1),
    );
    final d = detect(point: near, previousBreakers: const [], zones: [zone]);
    expect(d, isA<HitExistingZone>());
  });
}