import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/calculate_recovery.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/evaluate_traffic_status.dart';

/// A1: cada plan dice cuánto queda para gastar por día durante el recorte.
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

  test('cuota diaria menos el recorte en los 3 modos', () {
    final today = DateTime(2026, 12, 9);
    // Planificado hasta hoy: $30. Gastado: $36 → déficit $6, quedan 7 días.
    final s = evaluate(cycle: cycle, spentBeforeToday: 20, spentToday: 16, today: today);
    final plans = recovery(cycle: cycle, summary: s, today: today);

    expect(plans[0].dailyAllowance, closeTo(10 - 6 / 7, 0.001)); // Suave
    expect(plans[1].dailyAllowance, closeTo(8, 0.001)); // Express: -$2 × 3 días
    expect(plans[2].dailyAllowance, closeTo(7, 0.001)); // Finde: -$3 × 2 días
  });

  test('nunca queda negativo aunque el déficit sea enorme', () {
    final today = DateTime(2026, 12, 15);
    // Penúltimo día con $40 de más: recortar $40 en 1 día deja $0, no -$30.
    final s = evaluate(cycle: cycle, spentBeforeToday: 80, spentToday: 50, today: today);
    final plans = recovery(cycle: cycle, summary: s, today: today);

    for (final plan in plans) {
      expect(plan.dailyAllowance, greaterThanOrEqualTo(0));
    }
    expect(plans.first.dailyAllowance, 0);
  });
}