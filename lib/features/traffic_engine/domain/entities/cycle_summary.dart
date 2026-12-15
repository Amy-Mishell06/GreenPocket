import 'leftover_mode.dart';
import 'traffic_status.dart';

/// Foto del estado financiero de HOY. La calcula EvaluateTrafficStatus.
class CycleSummary {
  final TrafficStatus status;

  /// Lo planificado para hoy: presupuesto libre / días del ciclo, más la
  /// parte de los ingresos que le toca a hoy (A5).
  final double plannedDaily;

  /// Todo lo planificado desde el primer día hasta hoy incluido.
  final double plannedThroughToday;

  /// Cuota segura de hoy (planificado menos el recorte de compensación).
  final double todayQuota;

  final double spentToday;
  final double spentBeforeToday;

  /// Lo que sobró en días anteriores respecto al plan. Con
  /// [LeftoverMode.savings] es el Ahorro Base; con [LeftoverMode.nextDays]
  /// se va repartiendo en los días que quedan (ver [carriedToday]).
  final double baseSavings;

  /// Parte del sobrante que se suma a la cuota de hoy (A6). Es 0 cuando el
  /// sobrante va al Ahorro Base.
  final double carriedToday;

  /// Déficit arrastrado de días anteriores (lo gastado de más).
  final double deficit;

  /// Días que quedan, contando hoy.
  final int daysLeft;

  /// Lo que se puede gastar en el ciclo: presupuesto menos compromisos,
  /// más los ingresos recibidos.
  final double budget;

  /// Ingresos recibidos en el ciclo hasta hoy (A5).
  final double income;

  const CycleSummary({
    required this.status,
    required this.plannedDaily,
    required this.plannedThroughToday,
    required this.todayQuota,
    required this.spentToday,
    required this.spentBeforeToday,
    required this.baseSavings,
    required this.deficit,
    required this.daysLeft,
    required this.budget,
    this.income = 0,
    this.carriedToday = 0,
  });

  /// Colchón que queda para cubrir un exceso de hoy: el sobrante que no se
  /// sumó a la cuota de hoy.
  double get cushion =>
      (baseSavings - carriedToday).clamp(0, double.infinity).toDouble();

  /// "Disponible seguro hoy" (nunca negativo).
  double get availableToday =>
      (todayQuota - spentToday).clamp(0, double.infinity).toDouble();

  /// Cuánto se pasó hoy de la cuota (0 si no se pasó).
  double get overToday =>
      (spentToday - todayQuota).clamp(0, double.infinity).toDouble();

  double get totalSpent => spentBeforeToday + spentToday;

  double get remainingBudget => budget - totalSpent;

  /// Porcentaje de la cuota de hoy ya usado (0..∞).
  double get usageRatio => todayQuota <= 0
      ? (spentToday > 0 ? double.infinity : 0)
      : spentToday / todayQuota;
}