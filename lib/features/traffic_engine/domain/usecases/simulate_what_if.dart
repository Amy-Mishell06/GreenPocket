import '../entities/budget_cycle.dart';
import '../entities/what_if_result.dart';
import 'calculate_recovery.dart';
import 'evaluate_traffic_status.dart';

/// Simula un gasto hipotético HOY sin guardarlo.
class SimulateWhatIf {
  final EvaluateTrafficStatus _evaluate;
  final CalculateRecovery _recovery;

  const SimulateWhatIf({
    EvaluateTrafficStatus evaluate = const EvaluateTrafficStatus(),
    CalculateRecovery recovery = const CalculateRecovery(),
  })  : _evaluate = evaluate,
        _recovery = recovery;

  WhatIfResult call({
    required BudgetCycle cycle,
    required double spentBeforeToday,
    required double spentToday,
    required double amount,
    required DateTime today,
    Map<DateTime, double> spentByDay = const {},
  }) {
    final before = _evaluate(
      cycle: cycle,
      spentBeforeToday: spentBeforeToday,
      spentToday: spentToday,
      today: today,
      spentByDay: spentByDay,
    );
    final after = _evaluate(
      cycle: cycle,
      spentBeforeToday: spentBeforeToday,
      spentToday: spentToday + amount,
      today: today,
      spentByDay: spentByDay,
    );

    return WhatIfResult(
      amount: amount,
      before: before,
      after: after,
      plans: _recovery(cycle: cycle, summary: after, today: today),
    );
  }
}