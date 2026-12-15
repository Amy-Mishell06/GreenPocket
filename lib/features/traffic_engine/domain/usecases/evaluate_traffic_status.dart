import '../../../../core/constants/traffic_thresholds.dart';
import '../entities/budget_cycle.dart';
import '../entities/compensation_mode.dart';
import '../entities/cycle_summary.dart';
import '../entities/daily_plan.dart';
import '../entities/leftover_mode.dart';
import '../entities/traffic_status.dart';

/// Calcula el semáforo de hoy.
///
/// Reglas:
/// 1. Plan diario = presupuesto / días del ciclo. Un ingreso se reparte
///    entre el día en que llegó y los que quedan (ver [DailyPlan], A5).
/// 2. Comparando lo gastado antes de hoy con lo planificado:
///    - si se gastó MENOS → la diferencia es el Ahorro Base.
///    - si se gastó MÁS   → la diferencia es un déficit.
///    Si el ciclo reparte el sobrante (A6, [LeftoverMode.nextDays]), el
///    Ahorro Base se divide entre los días que quedan y sube la cuota de hoy.
/// 3. Cuota de hoy = plan diario (+ sobrante repartido) − recorte del modo
///    de compensación.
///    El Modo Express salda el déficit en una ventana de 3 días que empieza
///    el día en que el déficit creció; si la ventana venció sin saldarlo,
///    lo que quede se reparte como en el Modo Suave.
/// 4. Semáforo:
///    - Verde: se usó menos del 80 % de la cuota.
///    - Amarillo: se usó 80–100 %, o se pasó pero el colchón cubre el exceso.
///    - Rojo: se pasó y el colchón no alcanza, o se acabó el presupuesto.
///    El colchón es el Ahorro Base menos lo que ya se sumó a la cuota de hoy.
class EvaluateTrafficStatus {
  const EvaluateTrafficStatus();

  /// [spentByDay]: gasto de cada día anterior a hoy (clave: [BudgetCycle.dateOnly]).
  /// Solo lo usa el Modo Express para saber cuándo empezó su ventana; si
  /// viene vacío se asume que la ventana empieza hoy.
  /// [incomeByDay]: ingresos recibidos hasta hoy, por día (A5).
  CycleSummary call({
    required BudgetCycle cycle,
    required double spentBeforeToday,
    required double spentToday,
    required DateTime today,
    Map<DateTime, double> spentByDay = const {},
    Map<DateTime, double> incomeByDay = const {},
  }) {
    final plan = DailyPlan(cycle, incomeByDay: incomeByDay);
    final elapsed = cycle.elapsedDaysBefore(today);
    final daysLeft = cycle.daysLeftIncluding(today);
    final planned = plan.on(elapsed);

    final plannedSoFar = plan.through(elapsed);
    final baseSavings = _positive(plannedSoFar - spentBeforeToday);
    final deficit = _positive(spentBeforeToday - plannedSoFar);

    final carried = cycle.leftover == LeftoverMode.nextDays
        ? baseSavings / daysLeft
        : 0.0;

    final cut = _todayCut(cycle, plan, deficit, today, daysLeft, spentByDay);
    final quota = _positive(planned + carried - cut);

    final status = _status(
      budget: plan.spendable,
      totalSpent: spentBeforeToday + spentToday,
      spentToday: spentToday,
      quota: quota,
      cushion: baseSavings - carried,
    );

    return CycleSummary(
      status: status,
      plannedDaily: planned,
      plannedThroughToday: plannedSoFar + planned,
      todayQuota: quota,
      spentToday: spentToday,
      spentBeforeToday: spentBeforeToday,
      baseSavings: baseSavings,
      deficit: deficit,
      daysLeft: daysLeft,
      budget: plan.spendable,
      income: plan.totalIncome,
      carriedToday: carried,
    );
  }

  /// Cuánto se recorta hoy para pagar el déficit según el modo elegido.
  double _todayCut(
    BudgetCycle cycle,
    DailyPlan plan,
    double deficit,
    DateTime today,
    int daysLeft,
    Map<DateTime, double> spentByDay,
  ) {
    if (deficit <= 0) return 0;

    switch (cycle.mode) {
      case CompensationMode.soft:
        return deficit / daysLeft;
      case CompensationMode.express:
        final remaining = _expressDaysRemaining(cycle, plan, today, spentByDay);
        if (remaining <= 0) return deficit / daysLeft; // ventana vencida: suave
        return deficit / (remaining < daysLeft ? remaining : daysLeft);
      case CompensationMode.weekend:
        final weekendDays = cycle.weekendDaysFrom(today);
        if (weekendDays == 0) return deficit / daysLeft; // sin fin de semana: suave
        return BudgetCycle.isWeekend(today) ? deficit / weekendDays : 0;
    }
  }

  /// Días que le quedan a la ventana Express, contando hoy.
  ///
  /// Recorre los días anteriores calculando el déficit con el que empezó
  /// cada uno; la ventana arranca el último día en que ese déficit creció.
  /// Así el recorte se mantiene fijo (déficit / días restantes de la
  /// ventana) y el déficit queda saldado de verdad en 3 días.
  int _expressDaysRemaining(
    BudgetCycle cycle,
    DailyPlan plan,
    DateTime today,
    Map<DateTime, double> spentByDay,
  ) {
    const window = TrafficThresholds.expressRecoveryDays;
    if (spentByDay.isEmpty) return window;

    final elapsed = cycle.elapsedDaysBefore(today);
    final start = BudgetCycle.dateOnly(cycle.startDate);
    var spent = 0.0;
    var previousDeficit = 0.0;
    var windowStart = elapsed;

    for (var k = 1; k <= elapsed; k++) {
      final day = DateTime.utc(start.year, start.month, start.day + k - 1);
      spent += spentByDay[day] ?? 0;
      final deficit = _positive(spent - plan.through(k));
      if (deficit > previousDeficit + 0.004) windowStart = k;
      previousDeficit = deficit;
    }
    return window - (elapsed - windowStart);
  }

  TrafficStatus _status({
    required double budget,
    required double totalSpent,
    required double spentToday,
    required double quota,
    required double cushion,
  }) {
    if (totalSpent > budget) return TrafficStatus.red;

    final over = spentToday - quota;
    if (over > 0) {
      return cushion >= over ? TrafficStatus.yellow : TrafficStatus.red;
    }

    if (quota <= 0) return TrafficStatus.yellow;
    return spentToday / quota < TrafficThresholds.yellowUsageRatio
        ? TrafficStatus.green
        : TrafficStatus.yellow;
  }

  double _positive(double v) => v > 0 ? v : 0;
}