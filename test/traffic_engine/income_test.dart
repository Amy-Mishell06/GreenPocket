import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/daily_plan.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/calculate_recovery.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/evaluate_traffic_status.dart';

/// A5.2: un ingreso sube la cuota del día en que llega y de los que quedan.
void main() {
  const evaluate = EvaluateTrafficStatus();
  const recovery = CalculateRecovery();

  // $100 en 10 días (lun 7 dic → mié 16 dic) = $10/día.
  final cycle = BudgetCycle(
    id: 'test',
    budget: 100,
    startDate: DateTime(2026, 12, 7),
    endDate: DateTime(2026, 12, 16),
  );

  DateTime day(int d) => BudgetCycle.dateOnly(DateTime(2026, 12, d));

  group('DailyPlan', () {
    test('sin ingresos todos los días valen lo mismo', () {
      final plan = DailyPlan(cycle);
      expect(plan.on(0), 10);
      expect(plan.on(9), 10);
      expect(plan.through(3), 30);
      expect(plan.spendable, 100);
    });

    test('un ingreso se reparte desde su día hasta el final', () {
      // $20 el miércoles 9 (día 3 de 10): quedan 8 días → +$2.50/día.
      final plan = DailyPlan(cycle, incomeByDay: {day(9): 20});
      expect(plan.on(1), 10); // martes: antes del ingreso, no cambia
      expect(plan.on(2), 12.5);
      expect(plan.on(9), 12.5);
      expect(plan.through(2), 20); // los días pasados quedan igual
      expect(plan.totalIncome, 20);
      expect(plan.spendable, 120);
    });

    test('un ingreso anterior al ciclo cuenta desde el primer día', () {
      final plan = DailyPlan(cycle, incomeByDay: {day(1): 10});
      expect(plan.on(0), 11);
    });
  });

  group('EvaluateTrafficStatus con ingresos', () {
    test('el ingreso de hoy sube la cuota de hoy', () {
      final s = evaluate(
        cycle: cycle,
        spentBeforeToday: 20,
        spentToday: 0,
        today: DateTime(2026, 12, 9),
        incomeByDay: {day(9): 20},
      );
      expect(s.plannedDaily, 12.5);
      expect(s.todayQuota, 12.5);
      expect(s.budget, 120);
      expect(s.income, 20);
    });

    test('un ingreso de días anteriores también suma al Ahorro Base', () {
      // $20 el día 1 → +$2/día. Hasta el miércoles se planificaron $24.
      final s = evaluate(
        cycle: cycle,
        spentBeforeToday: 20,
        spentToday: 0,
        today: DateTime(2026, 12, 9),
        incomeByDay: {day(7): 20},
      );
      expect(s.baseSavings, closeTo(4, 0.001));
    });

    test('con un ingreso, pasar el presupuesto original ya no es Rojo', () {
      // Gastó $101 de $100, pero recibió $10: aún le quedan $9.
      final s = evaluate(
        cycle: cycle,
        spentBeforeToday: 95,
        spentToday: 6,
        today: DateTime(2026, 12, 15),
        incomeByDay: {day(8): 10},
      );
      expect(s.budget, 110);
      expect(s.status, isNot(TrafficStatus.red));
    });

    test('sin ingresos todo queda como antes', () {
      final s = evaluate(
        cycle: cycle,
        spentBeforeToday: 20,
        spentToday: 5,
        today: DateTime(2026, 12, 9),
      );
      expect(s.plannedThroughToday, 30);
      expect(s.income, 0);
      expect(s.budget, 100);
    });
  });

  test('el plan de compensación usa la cuota con ingresos', () {
    final today = DateTime(2026, 12, 9);
    // Planificado hasta hoy: $20 + $12.50 = $32.50. Gastado: $36 → déficit $3.50.
    final s = evaluate(
      cycle: cycle,
      spentBeforeToday: 20,
      spentToday: 16,
      today: today,
      incomeByDay: {day(9): 20},
    );
    final plans = recovery(cycle: cycle, summary: s, today: today);

    expect(plans.first.deficit, closeTo(3.5, 0.001));
    expect(plans.first.dailyCut, closeTo(0.5, 0.001)); // $3.50 / 7 días
    expect(plans.first.dailyAllowance, closeTo(12, 0.001)); // $12.50 - $0.50
  });
}