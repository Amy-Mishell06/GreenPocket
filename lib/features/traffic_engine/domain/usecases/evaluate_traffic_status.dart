import '../../../../core/constants/traffic_thresholds.dart';
import '../entities/budget_cycle.dart';
import '../entities/compensation_mode.dart';
import '../entities/cycle_summary.dart';
import '../entities/traffic_status.dart';

/// Calcula el semáforo de hoy.
///
/// Reglas:
/// 1. Plan diario = presupuesto / días del ciclo.
/// 2. Comparando lo gastado antes de hoy con lo planificado:
///    - si se gastó MENOS → la diferencia es el Ahorro Base.
///    - si se gastó MÁS   → la diferencia es un déficit.
/// 3. Cuota de hoy = plan diario − recorte del modo de compensación.
/// 4. Semáforo:
///    - Verde: se usó menos del 80 % de la cuota.
///    - Amarillo: se usó 80–100 %, o se pasó pero el Ahorro Base cubre el exceso.
///    - Rojo: se pasó y el Ahorro Base no alcanza, o se acabó el presupuesto.
class EvaluateTrafficStatus {
  const EvaluateTrafficStatus();

  CycleSummary call({
    required BudgetCycle cycle,
    required double spentBeforeToday,
    required double spentToday,
    required DateTime today,
  }) {
    final planned = cycle.plannedDaily;
    final elapsed = cycle.elapsedDaysBefore(today);
    final daysLeft = cycle.daysLeftIncluding(today);

    final plannedSoFar = planned * elapsed;
    final baseSavings = _positive(plannedSoFar - spentBeforeToday);
    final deficit = _positive(spentBeforeToday - plannedSoFar);

    final cut = _todayCut(cycle, deficit, today, daysLeft);
    final quota = _positive(planned - cut);

    final status = _status(
      budget: cycle.budget,
      totalSpent: spentBeforeToday + spentToday,
      spentToday: spentToday,
      quota: quota,
      baseSavings: baseSavings,
    );

    return CycleSummary(
      status: status,
      plannedDaily: planned,
      todayQuota: quota,
      spentToday: spentToday,
      spentBeforeToday: spentBeforeToday,
      baseSavings: baseSavings,
      deficit: deficit,
      daysLeft: daysLeft,
      budget: cycle.budget,
    );
  }

  /// Cuánto se recorta hoy para pagar el déficit según el modo elegido.
  double _todayCut(
    BudgetCycle cycle,
    double deficit,
    DateTime today,
    int daysLeft,
  ) {
    if (deficit <= 0) return 0;

    switch (cycle.mode) {
      case CompensationMode.soft:
        return deficit / daysLeft;
      case CompensationMode.express:
        final days = daysLeft < TrafficThresholds.expressRecoveryDays
            ? daysLeft
            : TrafficThresholds.expressRecoveryDays;
        return deficit / days;
      case CompensationMode.weekend:
        final weekendDays = cycle.weekendDaysFrom(today);
        if (weekendDays == 0) return deficit / daysLeft; // sin fin de semana: suave
        return BudgetCycle.isWeekend(today) ? deficit / weekendDays : 0;
    }
  }

  TrafficStatus _status({
    required double budget,
    required double totalSpent,
    required double spentToday,
    required double quota,
    required double baseSavings,
  }) {
    if (totalSpent > budget) return TrafficStatus.red;

    final over = spentToday - quota;
    if (over > 0) {
      return baseSavings >= over ? TrafficStatus.yellow : TrafficStatus.red;
    }

    if (quota <= 0) return TrafficStatus.yellow;
    return spentToday / quota < TrafficThresholds.yellowUsageRatio
        ? TrafficStatus.green
        : TrafficStatus.yellow;
  }

  double _positive(double v) => v > 0 ? v : 0;
}