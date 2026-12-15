import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/compensation_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/leftover_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/evaluate_traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/track_savings_goal.dart';

/// A7: meta de ahorro que se aparta al inicio, como un gasto fijo.
void main() {
  const evaluate = EvaluateTrafficStatus();
  const track = TrackSavingsGoal();

  // $100 en 10 días (lun 7 dic → mié 16 dic) con meta de $30:
  // quedan $70 para gastar = $7/día, y se apartan $3/día.
  BudgetCycle cycle({
    double goal = 30,
    LeftoverMode leftover = LeftoverMode.savings,
  }) => BudgetCycle(
        id: 'test',
        budget: 100,
        startDate: DateTime(2026, 12, 7),
        endDate: DateTime(2026, 12, 16),
        savingsGoal: goal,
        leftover: leftover,
      );

  final wednesday = DateTime(2026, 12, 9); // día 3

  test('la meta se aparta y baja la cuota diaria', () {
    final c = cycle();
    expect(c.spendable, 70);
    expect(c.plannedDaily, 7);
    expect(c.savingsGoalPerDay, 3);

    final s = evaluate(
      cycle: c,
      spentBeforeToday: 0,
      spentToday: 0,
      today: DateTime(2026, 12, 7),
    );
    expect(s.todayQuota, 7);
    expect(s.budget, 70);
  });

  test('una meta mayor al presupuesto deja 0 para gastar', () {
    expect(cycle(goal: 120).spendable, 0);
  });

  test('sin meta no hay avance que mostrar', () {
    final c = cycle(goal: 0);
    final s = evaluate(cycle: c, spentBeforeToday: 0, spentToday: 0, today: wednesday);
    expect(track(cycle: c, summary: s, today: wednesday), isNull);
  });

  test('avance según los días y Ahorro Base encima', () {
    final c = cycle();
    final s = evaluate(
      cycle: c,
      spentBeforeToday: 10, // se planificaron 14 → Ahorro Base 4
      spentToday: 0,
      today: wednesday,
    );
    final p = track(cycle: c, summary: s, today: wednesday)!;

    expect(p.perDay, 3);
    expect(p.setAsideSoFar, 9); // 3 días × $3
    expect(p.ratio, closeTo(0.3, 0.0001));
    expect(p.onTrack, isTrue);
    expect(p.extra, 4);
    expect(p.projected, 34);
  });

  test('si el sobrante se reparte, no se suma encima de la meta', () {
    final c = cycle(leftover: LeftoverMode.nextDays);
    final s = evaluate(cycle: c, spentBeforeToday: 10, spentToday: 0, today: wednesday);
    final p = track(cycle: c, summary: s, today: wednesday)!;
    expect(p.extra, 0);
    expect(p.projected, 30);
  });

  test('pasarse del presupuesto libre se come la meta', () {
    final c = cycle();
    final s = evaluate(
      cycle: c,
      spentBeforeToday: 60,
      spentToday: 15, // total 75: $5 más de los $70 libres
      today: wednesday,
    );
    final p = track(cycle: c, summary: s, today: wednesday)!;

    expect(s.status, TrafficStatus.red);
    expect(p.spentFromGoal, 5);
    expect(p.onTrack, isFalse);
    expect(p.projected, 25);
  });

  test('el último día la meta queda apartada completa', () {
    final c = cycle();
    final last = DateTime(2026, 12, 16);
    final s = evaluate(cycle: c, spentBeforeToday: 63, spentToday: 0, today: last);
    final p = track(cycle: c, summary: s, today: last)!;
    expect(p.setAsideSoFar, closeTo(30, 0.0001));
    expect(p.ratio, 1);
  });

  test('copyWith conserva la meta', () {
    expect(cycle().copyWith(mode: CompensationMode.express).savingsGoal, 30);
  });
}