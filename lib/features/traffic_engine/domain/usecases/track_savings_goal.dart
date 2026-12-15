import '../entities/budget_cycle.dart';
import '../entities/cycle_summary.dart';
import '../entities/leftover_mode.dart';
import '../entities/savings_goal_progress.dart';

/// Calcula el avance de la meta de ahorro (A7).
///
/// La meta se aparta al inicio, así que ya está descontada de la cuota
/// diaria. Se cumple mientras el gasto total no pase del presupuesto libre;
/// si pasa, lo que sobra sale de la meta. El Ahorro Base (si el sobrante no
/// se reparte) se suma encima.
class TrackSavingsGoal {
  const TrackSavingsGoal();

  /// Devuelve null si el ciclo no tiene meta.
  SavingsGoalProgress? call({
    required BudgetCycle cycle,
    required CycleSummary summary,
    required DateTime today,
  }) {
    final goal = cycle.savingsGoal;
    if (goal <= 0) return null;

    final perDay = cycle.savingsGoalPerDay;
    final days = cycle.elapsedDaysBefore(today) + 1; // hoy incluido
    final setAside = perDay * days;

    final over = summary.totalSpent - summary.budget;
    final spentFromGoal = over <= 0 ? 0.0 : (over < goal ? over : goal);

    return SavingsGoalProgress(
      goal: goal,
      perDay: perDay,
      setAsideSoFar: setAside < goal ? setAside : goal,
      spentFromGoal: spentFromGoal,
      extra: cycle.leftover == LeftoverMode.savings ? summary.baseSavings : 0,
    );
  }
}