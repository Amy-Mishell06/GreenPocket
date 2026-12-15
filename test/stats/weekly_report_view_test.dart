import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:green_pocket/core/constants/expense_categories.dart';
import 'package:green_pocket/features/expenses/domain/entities/expense.dart';
import 'package:green_pocket/features/expenses/domain/repositories/i_expense_repository.dart';
import 'package:green_pocket/features/stats/presentation/providers/stats_provider.dart';
import 'package:green_pocket/features/stats/presentation/widgets/weekly_report_view.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/commitment.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/compensation_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/repositories/i_budget_repository.dart';
import 'package:green_pocket/features/traffic_engine/presentation/providers/traffic_engine_provider.dart';

/// C11: la pestaña Reporte se dibuja sin desbordes en un teléfono angosto
/// y al tocar una barra muestra esa semana.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final now = DateTime(2026, 12, 16, 10);
  final cycle = BudgetCycle(
    id: 'c',
    budget: 140,
    startDate: DateTime(2026, 12, 7),
    endDate: DateTime(2026, 12, 20),
  );
  final movements = [
    Expense(
      id: 'a',
      cycleId: 'c',
      amount: 6,
      category: ExpenseCategory.food,
      description: 'Almuerzo',
      source: ExpenseSource.manual,
      spentAt: DateTime(2026, 12, 15, 13),
    ),
    Expense(
      id: 'b',
      cycleId: 'c',
      amount: 18,
      category: ExpenseCategory.leisure,
      description: 'Cine',
      source: ExpenseSource.manual,
      spentAt: DateTime(2026, 12, 11, 20),
    ),
  ];

  testWidgets('se dibuja en 360 dp y cambia de semana', (tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final expenses = _FakeExpenses(movements);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => TrafficEngineProvider(
              budgetRepository: _FakeBudgets(cycle),
              expenseRepository: expenses,
              clock: () => now,
            )..init(),
          ),
          ChangeNotifierProvider(
            create: (context) => StatsProvider(
              expenseRepository: expenses,
              engine: context.read<TrafficEngineProvider>(),
              clock: () => now,
            )..init(),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: WeeklyReportView(padding: EdgeInsets.all(20))),
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(tester.takeException(), isNull);
    expect(find.text('Informe del detective Mochi'), findsOneWidget);
    expect(find.text('Esta semana'), findsOneWidget);
    expect(find.textContaining('Comida se llevó el 100%'), findsOneWidget);

    // La semana anterior (lunes 7): el cine.
    await tester.tap(find.bySemanticsLabel(RegExp('Semana del 7 dic')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Semana del 7 dic al 13 dic'), findsOneWidget);
    expect(find.text('Ocio'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Desmonta los providers para que no queden temporizadores.
    await tester.pumpWidget(const SizedBox());
  });
}

class _FakeBudgets implements IBudgetRepository {
  final BudgetCycle cycle;
  _FakeBudgets(this.cycle);

  @override
  Stream<BudgetCycle?> watchActiveCycle() => Stream.value(cycle);

  @override
  Stream<List<Commitment>> watchCommitments(String cycleId) =>
      Stream.value(const []);

  @override
  Future<void> startCycle(BudgetCycle cycle, {List<Commitment> commitments = const []}) async {}

  @override
  Future<void> updateCycle(BudgetCycle cycle, {List<Commitment> commitments = const []}) async {}

  @override
  Future<void> changeCompensationMode(String cycleId, CompensationMode mode) async {}
}

class _FakeExpenses implements IExpenseRepository {
  final List<Expense> items;
  _FakeExpenses(this.items);

  @override
  Stream<List<Expense>> watchExpenses(String cycleId) =>
      Stream.value(items.where((e) => e.cycleId == cycleId).toList());

  @override
  Stream<List<Expense>> watchSince(DateTime since) =>
      Stream.value(items.where((e) => !e.spentAt.isBefore(since)).toList());

  @override
  Future<void> addExpense(Expense expense) async {}

  @override
  Future<void> deleteExpense(String id) async {}

  @override
  Future<void> restoreExpense(String id) async {}

  @override
  Future<List<Expense>> getMarginBreakersWithLocation({DateTime? since}) async =>
      const [];
}
