import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/constants/expense_categories.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:green_pocket/features/expenses/domain/entities/expense.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/commitment.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/compensation_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/leftover_mode.dart';
import 'package:green_pocket/features/traffic_engine/presentation/providers/traffic_engine_provider.dart';

/// C9: frecuencia de cada compromiso fijo. C8: editar el presupuesto activo.
void main() {
  // Lunes 14 de diciembre de 2026.
  final monday = DateTime(2026, 12, 14);

  group('Veces que se paga en el presupuesto', () {
    test('una vez, todos los días y cada semana', () {
      expect(Commitment.occurrences(CommitmentFrequency.once, 15), 1);
      expect(Commitment.occurrences(CommitmentFrequency.daily, 15), 15);
      expect(Commitment.occurrences(CommitmentFrequency.weekly, 15), 3);
      expect(Commitment.occurrences(CommitmentFrequency.weekly, 14), 2);
    });

    test('lunes a viernes cuenta solo los días laborables', () {
      // 14 días desde un lunes: dos semanas completas = 10 días laborables.
      expect(
        Commitment.occurrences(
          CommitmentFrequency.weekdays,
          14,
          start: monday,
        ),
        10,
      );
      // Desde un sábado, 3 días: sábado, domingo y lunes → solo el lunes.
      expect(
        Commitment.occurrences(
          CommitmentFrequency.weekdays,
          3,
          start: DateTime(2026, 12, 19),
        ),
        1,
      );
    });

    test('algunos días por semana', () {
      expect(
        Commitment.occurrences(
          CommitmentFrequency.perWeek,
          14,
          timesPerWeek: 3,
        ),
        6,
      );
      // Nunca más veces que días ni menos de una.
      expect(
        Commitment.occurrences(CommitmentFrequency.perWeek, 2, timesPerWeek: 1),
        1,
      );
    });

    test('el pasaje de lunes a viernes aparta menos que uno diario', () {
      const bus = Commitment(
        id: 'b',
        title: 'Pasaje',
        amount: 1.25,
        frequency: CommitmentFrequency.weekdays,
      );
      expect(bus.totalFor(14, start: monday), closeTo(12.5, 1e-9));
      expect(bus.isRecurring, isTrue);
      expect(bus.frequencyLabel, 'Lunes a viernes');
    });

    test('el pasaje sugerido ya viene de lunes a viernes', () {
      expect(CommitmentPreset.bus.frequency, CommitmentFrequency.weekdays);
      expect(CommitmentPreset.spotify.frequency, CommitmentFrequency.once);
    });
  });

  group('Persistencia', () {
    late AppDatabase db;
    late BudgetRepositoryImpl budgets;
    late ExpenseRepositoryImpl expenses;
    late TrafficEngineProvider engine;

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 50));

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      budgets = BudgetRepositoryImpl(db.cyclesDao);
      expenses = ExpenseRepositoryImpl(db.expensesDao);
      engine = TrafficEngineProvider(
        budgetRepository: budgets,
        expenseRepository: expenses,
        clock: () => DateTime(2026, 12, 16, 10),
      )..init();
      await settle();
    });

    tearDown(() async {
      engine.dispose();
      await db.close();
    });

    test('la frecuencia se guarda y se lee', () async {
      await engine.startCycle(
        budget: 100,
        start: monday,
        end: DateTime(2026, 12, 27),
        mode: CompensationMode.soft,
        commitments: const [
          Commitment(
            id: 'g',
            title: 'Gimnasio',
            amount: 2,
            frequency: CommitmentFrequency.perWeek,
            timesPerWeek: 2,
            iconKey: 'gym',
          ),
        ],
      );
      await settle();
      final saved = engine.commitments.single;
      expect(saved.frequency, CommitmentFrequency.perWeek);
      expect(saved.timesPerWeek, 2);
      // 14 días, 2 por semana = 4 veces × $2.
      expect(engine.cycle?.reserved, closeTo(8, 0.001));
    });

    test('editar cambia monto, fin y compromisos sin perder gastos', () async {
      await engine.startCycle(
        budget: 100,
        start: monday,
        end: DateTime(2026, 12, 23),
        mode: CompensationMode.soft,
        commitments: const [
          Commitment(id: 's', title: 'Spotify', amount: 3.5, iconKey: 'spotify'),
        ],
      );
      await settle();
      final cycleId = engine.cycle!.id;
      await expenses.addExpense(
        Expense(
          id: 'e1',
          cycleId: cycleId,
          amount: 12,
          category: ExpenseCategory.food,
          description: 'Almuerzo',
          source: ExpenseSource.manual,
          spentAt: DateTime(2026, 12, 15, 13),
        ),
      );
      await settle();

      await engine.updateCycle(
        budget: 150,
        end: DateTime(2026, 12, 27),
        mode: CompensationMode.express,
        commitments: const [
          Commitment(
            id: 'b',
            title: 'Pasaje',
            amount: 1.25,
            frequency: CommitmentFrequency.weekdays,
            iconKey: 'bus',
          ),
        ],
        leftover: LeftoverMode.nextDays,
        savingsGoal: 20,
      );
      await settle();

      final cycle = engine.cycle!;
      expect(cycle.id, cycleId);
      expect(cycle.budget, 150);
      expect(cycle.startDate.day, 14);
      expect(cycle.endDate.day, 27);
      expect(cycle.mode, CompensationMode.express);
      expect(cycle.leftover, LeftoverMode.nextDays);
      expect(cycle.savingsGoal, 20);
      expect(cycle.reserved, closeTo(12.5, 0.001));
      expect(engine.commitments.map((c) => c.title), ['Pasaje']);
      expect(engine.expenses.map((e) => e.id), ['e1']);
    });

    test('al editar, el fin no puede quedar antes de hoy', () async {
      await engine.startCycle(
        budget: 100,
        start: monday,
        end: DateTime(2026, 12, 23),
        mode: CompensationMode.soft,
      );
      await settle();
      await engine.updateCycle(
        budget: 100,
        end: DateTime(2026, 12, 15),
        mode: CompensationMode.soft,
      );
      await settle();
      expect(engine.cycle!.endDate.day, 16);
    });
  });
}
