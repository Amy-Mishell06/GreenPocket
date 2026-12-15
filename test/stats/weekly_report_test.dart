import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/constants/expense_categories.dart';
import 'package:green_pocket/features/expenses/domain/entities/expense.dart';
import 'package:green_pocket/features/stats/domain/weekly_report.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';

/// C11: estadísticas semanales y pistas del detective Mochi.
void main() {
  const build = BuildWeeklyReport();
  // Miércoles 16 de diciembre de 2026; la semana empieza el lunes 14.
  final today = DateTime(2026, 12, 16, 18);

  var n = 0;
  Expense move(
    DateTime at,
    double amount, {
    ExpenseCategory category = ExpenseCategory.food,
    String description = '',
    String cycleId = 'c',
    ExpenseKind kind = ExpenseKind.expense,
  }) => Expense(
    id: 'e${n++}',
    cycleId: cycleId,
    amount: amount,
    category: category,
    description: description,
    source: ExpenseSource.manual,
    spentAt: at,
    kind: kind,
  );

  test('agrupa por semana de lunes a domingo', () {
    final report = build(
      today: today,
      movements: [
        move(DateTime(2026, 12, 14, 9), 5),
        move(DateTime(2026, 12, 16, 12), 3, category: ExpenseCategory.transport),
        move(DateTime(2026, 12, 13, 20), 10), // domingo: semana anterior
        move(DateTime(2026, 12, 7), 4),
      ],
    );
    expect(report.weeks, hasLength(6));
    expect(report.current.start, DateTime(2026, 12, 14));
    expect(report.current.spent, 8);
    expect(report.weeks[4].spent, 14);
    expect(report.current.categoriesSorted.first.key, ExpenseCategory.food);
  });

  test('los ingresos no cuentan como gasto', () {
    final report = build(
      today: today,
      movements: [
        move(DateTime(2026, 12, 15), 20, kind: ExpenseKind.income),
        move(DateTime(2026, 12, 15), 6),
      ],
    );
    expect(report.current.spent, 6);
    expect(report.current.income, 20);
    expect(report.current.count, 1);
  });

  test('lo que sobró usa lo planeado del presupuesto activo hasta hoy', () {
    // $70 en 7 días desde el lunes 14 = $10 por día.
    final cycle = BudgetCycle(
      id: 'c',
      budget: 70,
      startDate: DateTime(2026, 12, 14),
      endDate: DateTime(2026, 12, 20),
    );
    final report = build(
      today: today,
      cycle: cycle,
      movements: [
        move(DateTime(2026, 12, 14), 4),
        move(DateTime(2026, 12, 15), 12),
      ],
    );
    // Lun, mar y mié: 30 planeados − 16 gastados = 14.
    expect(report.current.saved, closeTo(14, 1e-9));
    // La semana pasada no toca el presupuesto activo.
    expect(report.weeks[4].saved, isNull);
  });

  test('las pistas del detective', () {
    final report = build(
      today: today,
      movements: [
        move(DateTime(2026, 12, 14), 6),
        move(DateTime(2026, 12, 15), 2, category: ExpenseCategory.transport),
        move(DateTime(2026, 12, 11), 25, description: 'Zapatos'),
        move(DateTime(2026, 12, 9), 5),
        move(DateTime(2026, 12, 4), 30),
      ],
    );
    final clues = report.clues;
    expect(clues.topCategory, ExpenseCategory.food);
    expect(clues.topCategoryShare, closeTo(0.75, 1e-9));
    expect(clues.changeVsLastWeek, closeTo(8 - 30, 1e-9));
    expect(clues.biggestExpense?.amount, 30);
    // Viernes: 25 y 30 en dos viernes distintos → el día más caro.
    expect(clues.busiestWeekday, DateTime.friday);
  });

  test('sin gastos no hay datos ni pistas', () {
    final report = build(today: today, movements: const []);
    expect(report.hasData, isFalse);
    expect(report.clues.isEmpty, isTrue);
  });
}
