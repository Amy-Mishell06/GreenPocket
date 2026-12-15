import 'compensation_mode.dart';
import 'leftover_mode.dart';
import 'user_profile.dart';

/// Ciclo de presupuesto. Las fechas se tratan como días completos.
class BudgetCycle {
  final String id;
  final double budget;
  final DateTime startDate;
  final DateTime endDate;
  final CompensationMode mode;

  /// Perfil elegido al crear el ciclo (null en ciclos anteriores a los perfiles).
  final UserProfile? profile;

  /// Dinero apartado al inicio para compromisos fijos (suscripciones, pasaje…).
  /// No se registra como gasto: ya está descontado de lo que se puede gastar.
  final double reserved;

  /// Destino de lo que sobra cada día (A6): Ahorro Base o días que quedan.
  final LeftoverMode leftover;

  /// Meta de ahorro del ciclo (A7). Se aparta al inicio, como un compromiso
  /// fijo: no se puede gastar y baja la cuota diaria.
  final double savingsGoal;

  const BudgetCycle({
    required this.id,
    required this.budget,
    required this.startDate,
    required this.endDate,
    this.mode = CompensationMode.soft,
    this.profile,
    this.reserved = 0,
    this.leftover = LeftoverMode.savings,
    this.savingsGoal = 0,
  });

  BudgetCycle copyWith({CompensationMode? mode}) => BudgetCycle(
        id: id,
        budget: budget,
        startDate: startDate,
        endDate: endDate,
        mode: mode ?? this.mode,
        profile: profile,
        reserved: reserved,
        leftover: leftover,
        savingsGoal: savingsGoal,
      );

  /// Días totales del ciclo (inicio y fin incluidos).
  int get totalDays => _daysBetween(startDate, endDate) + 1;

  /// Lo que se puede gastar en el ciclo: presupuesto menos lo apartado
  /// (compromisos fijos y meta de ahorro).
  double get spendable {
    final free = budget - reserved - savingsGoal;
    return free > 0 ? free : 0;
  }

  /// Cuánto apartar cada día para llegar a la meta de ahorro (A7).
  double get savingsGoalPerDay => savingsGoal / totalDays;

  /// Presupuesto planificado por día si se gastara parejo (docs/05_PERFILES.md):
  /// (presupuesto − compromisos − meta de ahorro) / días del ciclo.
  double get plannedDaily => spendable / totalDays;

  /// Días completos que ya pasaron antes de [today] (0 el primer día).
  int elapsedDaysBefore(DateTime today) =>
      _daysBetween(startDate, today).clamp(0, totalDays - 1);

  /// Días que quedan contando [today] (mínimo 1).
  int daysLeftIncluding(DateTime today) => totalDays - elapsedDaysBefore(today);

  /// Sábados y domingos desde [from] (incluido) hasta el fin del ciclo.
  int weekendDaysFrom(DateTime from) {
    var count = 0;
    var day = dateOnly(from);
    final end = dateOnly(endDate);
    while (!day.isAfter(end)) {
      if (isWeekend(day)) count++;
      day = DateTime.utc(day.year, day.month, day.day + 1);
    }
    return count;
  }

  /// true si [today] ya es posterior al último día del ciclo.
  bool hasEndedBy(DateTime today) => dateOnly(today).isAfter(dateOnly(endDate));

  bool contains(DateTime moment) {
    final d = dateOnly(moment);
    return !d.isBefore(dateOnly(startDate)) && !d.isAfter(dateOnly(endDate));
  }

  static bool isWeekend(DateTime d) =>
      d.weekday == DateTime.saturday || d.weekday == DateTime.sunday;

  /// Fecha sin hora, en UTC para que el conteo de días sea exacto.
  static DateTime dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  static int _daysBetween(DateTime a, DateTime b) =>
      dateOnly(b).difference(dateOnly(a)).inDays;
}