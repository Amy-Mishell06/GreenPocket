import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/expenses/domain/entities/leak_zone.dart';
import 'package:green_pocket/features/expenses/domain/usecases/detect_leak_zone.dart';

/// A2: un ciclo nuevo no arrastra las Zonas de Fuga del anterior
/// y las zonas caducan a los 30 días sin gastos ahí.
void main() {
  const window = LeakZoneWindow();

  LeakZone zoneHitOn(DateTime lastHit) => LeakZone(
        id: 'z1',
        latitude: -0.2105,
        longitude: -78.4887,
        radiusMeters: 100,
        hitCount: 3,
        lastHitAt: lastHit,
      );

  test('la ventana empieza el día que empezó el ciclo', () {
    final since = window(
      cycleStart: DateTime(2026, 12, 14, 9, 30),
      now: DateTime(2026, 12, 20),
    );
    expect(since, DateTime(2026, 12, 14));
  });

  test('en un ciclo largo, la ventana nunca pasa de 30 días atrás', () {
    final since = window(
      cycleStart: DateTime(2026, 10, 1),
      now: DateTime(2026, 12, 14),
    );
    expect(since, DateTime(2026, 12, 14).subtract(const Duration(days: 30)));
  });

  test('una zona del ciclo anterior ya no está activa', () {
    final since = window(cycleStart: DateTime(2026, 12, 14), now: DateTime(2026, 12, 15));
    expect(zoneHitOn(DateTime(2026, 12, 10)).isActiveSince(since), isFalse);
  });

  test('una zona con un gasto en este ciclo sigue activa', () {
    final since = window(cycleStart: DateTime(2026, 12, 14), now: DateTime(2026, 12, 15));
    expect(zoneHitOn(DateTime(2026, 12, 14, 13)).isActiveSince(since), isTrue);
  });
}