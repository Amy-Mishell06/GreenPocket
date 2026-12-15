import '../../../core/constants/expense_categories.dart';
import '../../expenses/domain/entities/expense.dart';
import '../../traffic_engine/domain/entities/budget_cycle.dart';
import '../../traffic_engine/domain/entities/daily_plan.dart';

/// Una semana (lunes a domingo) del reporte de estadísticas (C11).
class WeekStat {
  /// Lunes de la semana, sin hora.
  final DateTime start;
  final double spent;
  final double income;
  final int count;
  final Map<ExpenseCategory, double> byCategory;

  /// Lo que sobró frente a lo planeado en el presupuesto activo. Null si la
  /// semana no toca el presupuesto activo.
  final double? saved;

  const WeekStat({
    required this.start,
    required this.spent,
    required this.income,
    required this.count,
    required this.byCategory,
    this.saved,
  });

  DateTime get end => DateTime(start.year, start.month, start.day + 6);

  /// Categorías de la semana, de la que más gasto tuvo a la que menos.
  List<MapEntry<ExpenseCategory, double>> get categoriesSorted =>
      byCategory.entries.where((e) => e.value > 0).toList()
        ..sort((a, b) => b.value.compareTo(a.value));
}

/// Pistas que el detective Mochi encontró en los gastos.
class DetectiveClues {
  /// Categoría que más se llevó en la semana actual y su parte (0 a 1).
  final ExpenseCategory? topCategory;
  final double topCategoryShare;

  /// Gasto de esta semana menos el de la anterior (negativo = gastó menos).
  final double? changeVsLastWeek;

  /// Día de la semana (DateTime.monday…sunday) en que más se gasta en promedio.
  final int? busiestWeekday;

  /// El gasto más grande del período.
  final Expense? biggestExpense;

  const DetectiveClues({
    this.topCategory,
    this.topCategoryShare = 0,
    this.changeVsLastWeek,
    this.busiestWeekday,
    this.biggestExpense,
  });

  bool get isEmpty =>
      topCategory == null &&
      changeVsLastWeek == null &&
      busiestWeekday == null &&
      biggestExpense == null;
}

class WeeklyReport {
  /// De la semana más antigua a la actual.
  final List<WeekStat> weeks;
  final DetectiveClues clues;

  const WeeklyReport({required this.weeks, required this.clues});

  WeekStat get current => weeks.last;
  bool get hasData => weeks.any((w) => w.count > 0);
}

/// Arma el reporte de las últimas [weeks] semanas a partir de los
/// movimientos (de todos los presupuestos) y del presupuesto activo.
class BuildWeeklyReport {
  const BuildWeeklyReport();

  static DateTime weekStart(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));

  /// Primer día que entra en un reporte de [weeks] semanas hasta [today].
  static DateTime firstDay(DateTime today, {int weeks = 6}) {
    final monday = weekStart(today);
    return DateTime(monday.year, monday.month, monday.day - 7 * (weeks - 1));
  }

  WeeklyReport call({
    required List<Expense> movements,
    required DateTime today,
    BudgetCycle? cycle,
    int weeks = 6,
  }) {
    final first = firstDay(today, weeks: weeks);
    final starts = [
      for (var i = 0; i < weeks; i++)
        DateTime(first.year, first.month, first.day + 7 * i),
    ];

    final spent = List<double>.filled(weeks, 0);
    final income = List<double>.filled(weeks, 0);
    final count = List<int>.filled(weeks, 0);
    final byCategory = [for (var i = 0; i < weeks; i++) <ExpenseCategory, double>{}];
    final byWeekday = List<double>.filled(8, 0);
    final daysWithSpending = List<Set<DateTime>>.generate(8, (_) => {});
    Expense? biggest;

    for (final m in movements) {
      final day = DateTime(m.spentAt.year, m.spentAt.month, m.spentAt.day);
      if (day.isBefore(first) || day.isAfter(today)) continue;
      final i = _weekIndex(first, day);
      if (i < 0 || i >= weeks) continue;
      if (m.isIncome) {
        income[i] += m.amount;
        continue;
      }
      spent[i] += m.amount;
      count[i]++;
      byCategory[i][m.category] = (byCategory[i][m.category] ?? 0) + m.amount;
      byWeekday[day.weekday] += m.amount;
      daysWithSpending[day.weekday].add(day);
      if (biggest == null || m.amount > biggest.amount) biggest = m;
    }

    final saved = _savedByWeek(starts, movements, today, cycle);

    final stats = [
      for (var i = 0; i < weeks; i++)
        WeekStat(
          start: starts[i],
          spent: spent[i],
          income: income[i],
          count: count[i],
          byCategory: byCategory[i],
          saved: saved[i],
        ),
    ];

    return WeeklyReport(
      weeks: stats,
      clues: _clues(stats, byWeekday, daysWithSpending, biggest),
    );
  }

  static int _weekIndex(DateTime first, DateTime day) =>
      BudgetCycle.dateOnly(day).difference(BudgetCycle.dateOnly(first)).inDays ~/ 7;

  /// Por semana: lo planeado para sus días del presupuesto activo (hasta
  /// hoy) menos lo gastado esos días. Null si la semana no toca el ciclo.
  List<double?> _savedByWeek(
    List<DateTime> starts,
    List<Expense> movements,
    DateTime today,
    BudgetCycle? cycle,
  ) {
    final result = List<double?>.filled(starts.length, null);
    if (cycle == null) return result;

    final inCycle = movements.where((m) => m.cycleId == cycle.id);
    final incomeByDay = <DateTime, double>{};
    final spentByDay = <DateTime, double>{};
    for (final m in inCycle) {
      final d = BudgetCycle.dateOnly(m.spentAt);
      final map = m.isIncome ? incomeByDay : spentByDay;
      map[d] = (map[d] ?? 0) + m.amount;
    }
    final plan = DailyPlan(cycle, incomeByDay: incomeByDay);
    final cycleStart = BudgetCycle.dateOnly(cycle.startDate);
    final cycleEnd = BudgetCycle.dateOnly(cycle.endDate);
    final lastDay = BudgetCycle.dateOnly(today);

    for (var i = 0; i < starts.length; i++) {
      final s = BudgetCycle.dateOnly(starts[i]);
      double? total;
      for (var k = 0; k < 7; k++) {
        final d = DateTime.utc(s.year, s.month, s.day + k);
        if (d.isBefore(cycleStart) || d.isAfter(cycleEnd) || d.isAfter(lastDay)) {
          continue;
        }
        final index = d.difference(cycleStart).inDays;
        total = (total ?? 0) + plan.on(index) - (spentByDay[d] ?? 0);
      }
      result[i] = total;
    }
    return result;
  }

  DetectiveClues _clues(
    List<WeekStat> weeks,
    List<double> byWeekday,
    List<Set<DateTime>> daysWithSpending,
    Expense? biggest,
  ) {
    final current = weeks.last;
    final top = current.categoriesSorted.firstOrNull;
    final previous = weeks.length > 1 ? weeks[weeks.length - 2] : null;

    int? busiest;
    var best = 0.0;
    for (var wd = DateTime.monday; wd <= DateTime.sunday; wd++) {
      final days = daysWithSpending[wd].length;
      if (days == 0) continue;
      final avg = byWeekday[wd] / days;
      if (avg > best) {
        best = avg;
        busiest = wd;
      }
    }
    // Con pocos días registrados la pista no dice nada.
    final enoughDays = daysWithSpending.fold<int>(0, (s, d) => s + d.length) >= 4;

    return DetectiveClues(
      topCategory: top?.key,
      topCategoryShare: top == null || current.spent == 0
          ? 0
          : top.value / current.spent,
      changeVsLastWeek: previous != null && previous.count > 0 && current.count > 0
          ? current.spent - previous.spent
          : null,
      busiestWeekday: enoughDays ? busiest : null,
      biggestExpense: biggest,
    );
  }
}
