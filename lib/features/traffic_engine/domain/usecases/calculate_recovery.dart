import '../../../../core/constants/traffic_thresholds.dart';
import '../entities/budget_cycle.dart';
import '../entities/compensation_mode.dart';
import '../entities/compensation_plan.dart';
import '../entities/cycle_summary.dart';

/// Calcula las 3 estrategias para recuperar lo gastado de más
/// a partir de MAÑANA (Suave, Express y Fin de semana).
class CalculateRecovery {
  const CalculateRecovery();

  /// Devuelve una lista vacía si no hay déficit o si el ciclo termina hoy.
  List<CompensationPlan> call({
    required BudgetCycle cycle,
    required CycleSummary summary,
    required DateTime today,
  }) {
    final elapsedIncludingToday = cycle.elapsedDaysBefore(today) + 1;
    final plannedToEndOfToday = cycle.plannedDaily * elapsedIncludingToday;
    final deficit = summary.totalSpent - plannedToEndOfToday;

    final daysAfterToday = summary.daysLeft - 1;
    if (deficit <= 0.004 || daysAfterToday <= 0) return const [];

    // Lo que queda para gastar cada día del recorte (A1).
    double allowance(double cut) {
      final left = cycle.plannedDaily - cut;
      return left > 0 ? left : 0;
    }

    final plans = <CompensationPlan>[
      CompensationPlan(
        mode: CompensationMode.soft,
        deficit: deficit,
        dailyCut: deficit / daysAfterToday,
        daysAffected: daysAfterToday,
        dailyAllowance: allowance(deficit / daysAfterToday),
      ),
    ];

    final expressDays = daysAfterToday < TrafficThresholds.expressRecoveryDays
        ? daysAfterToday
        : TrafficThresholds.expressRecoveryDays;
    plans.add(CompensationPlan(
      mode: CompensationMode.express,
      deficit: deficit,
      dailyCut: deficit / expressDays,
      daysAffected: expressDays,
      dailyAllowance: allowance(deficit / expressDays),
    ));

    final tomorrow = DateTime.utc(today.year, today.month, today.day + 1);
    final weekendDays = cycle.weekendDaysFrom(tomorrow);
    if (weekendDays > 0) {
      plans.add(CompensationPlan(
        mode: CompensationMode.weekend,
        deficit: deficit,
        dailyCut: deficit / weekendDays,
        daysAffected: weekendDays,
        dailyAllowance: allowance(deficit / weekendDays),
      ));
    }

    return plans;
  }
}