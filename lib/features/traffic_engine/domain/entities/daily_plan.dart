import 'budget_cycle.dart';

/// Cuánto se planifica gastar cada día del ciclo, con los ingresos (A5).
///
/// Sin ingresos, todos los días valen [BudgetCycle.plannedDaily].
/// Un ingreso recibido el día `d` se reparte en partes iguales entre ese
/// día y los que quedan hasta el final del ciclo: sube la cuota de hoy en
/// adelante, pero no cambia lo que ya se planificó para los días pasados.
class DailyPlan {
  final BudgetCycle cycle;

  /// Suma de todos los ingresos tomados en cuenta.
  final double totalIncome;

  /// Extra que suman los ingresos a cada día, por índice (0 = primer día).
  final List<double> _extra;

  DailyPlan._(this.cycle, this.totalIncome, this._extra);

  /// [incomeByDay]: ingresos recibidos hasta hoy, agrupados por
  /// [BudgetCycle.dateOnly]. Un ingreso anterior al ciclo cuenta desde el
  /// primer día.
  factory DailyPlan(
    BudgetCycle cycle, {
    Map<DateTime, double> incomeByDay = const {},
  }) {
    final days = cycle.totalDays;
    final extra = List<double>.filled(days, 0);
    var total = 0.0;

    incomeByDay.forEach((day, amount) {
      if (amount <= 0) return;
      total += amount;
      final from = cycle.elapsedDaysBefore(day); // ya viene acotado al ciclo
      final share = amount / (days - from);
      for (var k = from; k < days; k++) {
        extra[k] += share;
      }
    });

    return DailyPlan._(cycle, total, extra);
  }

  /// Lo planificado para el día de índice [index] (0 = primer día).
  double on(int index) {
    final k = index.clamp(0, _extra.length - 1);
    return cycle.plannedDaily + _extra[k];
  }

  /// Suma de lo planificado en los primeros [days] días del ciclo.
  double through(int days) {
    var sum = 0.0;
    for (var k = 0; k < days && k < _extra.length; k++) {
      sum += on(k);
    }
    return sum;
  }

  /// Lo que se puede gastar en todo el ciclo: presupuesto libre + ingresos.
  double get spendable => cycle.spendable + totalIncome;
}