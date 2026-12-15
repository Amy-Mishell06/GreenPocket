import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/compensation_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/leftover_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/evaluate_traffic_status.dart';

/// A6: lo que sobra de un día va al Ahorro Base o a los días que quedan.
void main() {
  const evaluate = EvaluateTrafficStatus();

  // $100 en 10 días (lun 7 dic → mié 16 dic) = $10/día.
  BudgetCycle cycle(LeftoverMode leftover) => BudgetCycle(
        id: 'test',
        budget: 100,
        startDate: DateTime(2026, 12, 7),
        endDate: DateTime(2026, 12, 16),
        leftover: leftover,
      );

  // Miércoles 9 (día 3): se planificaron $20 y se gastaron $10 → sobran $10.
  final wednesday = DateTime(2026, 12, 9);

  test('por defecto el sobrante va al Ahorro Base', () {
    expect(LeftoverMode.fromKey(null), LeftoverMode.savings);
    expect(LeftoverMode.fromKey('nextDays'), LeftoverMode.nextDays);

    final s = evaluate(
      cycle: cycle(LeftoverMode.savings),
      spentBeforeToday: 10,
      spentToday: 0,
      today: wednesday,
    );
    expect(s.baseSavings, 10);
    expect(s.carriedToday, 0);
    expect(s.todayQuota, 10);
    expect(s.cushion, 10);
  });

  test('repartido: el sobrante sube la cuota de hoy', () {
    final s = evaluate(
      cycle: cycle(LeftoverMode.nextDays),
      spentBeforeToday: 10,
      spentToday: 0,
      today: wednesday,
    );
    // Quedan 8 días: $10 / 8 = $1.25 más hoy.
    expect(s.carriedToday, 1.25);
    expect(s.todayQuota, 11.25);
    expect(s.cushion, 8.75);
  });

  test('con la cuota más alta el mismo gasto queda en verde', () {
    final ahorro = evaluate(
      cycle: cycle(LeftoverMode.savings),
      spentBeforeToday: 10,
      spentToday: 8,
      today: wednesday,
    );
    final repartido = evaluate(
      cycle: cycle(LeftoverMode.nextDays),
      spentBeforeToday: 10,
      spentToday: 8,
      today: wednesday,
    );
    expect(ahorro.status, TrafficStatus.yellow); // 8 de 10 = 80 %
    expect(repartido.status, TrafficStatus.green); // 8 de 11.25 = 71 %
  });

  test('si se pasa, el resto del sobrante lo cubre', () {
    final s = evaluate(
      cycle: cycle(LeftoverMode.nextDays),
      spentBeforeToday: 10,
      spentToday: 15, // 3.75 de más; quedan 8.75 de colchón
      today: wednesday,
    );
    expect(s.status, TrafficStatus.yellow);
  });

  test('el último día recibe todo el sobrante', () {
    final s = evaluate(
      cycle: cycle(LeftoverMode.nextDays),
      spentBeforeToday: 81, // se planificaron 90 → sobran 9
      spentToday: 0,
      today: DateTime(2026, 12, 16),
    );
    expect(s.todayQuota, 19);
    expect(s.cushion, 0);
  });

  test('con déficit no hay nada que repartir', () {
    final s = evaluate(
      cycle: cycle(LeftoverMode.nextDays),
      spentBeforeToday: 28, // 8 de más
      spentToday: 0,
      today: wednesday,
    );
    expect(s.carriedToday, 0);
    expect(s.deficit, 8);
    expect(s.todayQuota, 9); // modo Suave: 10 − 8/8
  });

  test('copyWith conserva el destino del sobrante', () {
    final c = cycle(LeftoverMode.nextDays).copyWith(mode: CompensationMode.express);
    expect(c.leftover, LeftoverMode.nextDays);
  });
}