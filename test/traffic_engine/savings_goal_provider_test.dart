import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/compensation_mode.dart';
import 'package:green_pocket/features/traffic_engine/presentation/providers/traffic_engine_provider.dart';

/// A7.3: el provider crea el ciclo con la meta y expone su avance.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  late AppDatabase db;
  late TrafficEngineProvider engine;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    engine = TrafficEngineProvider(
      budgetRepository: BudgetRepositoryImpl(db.cyclesDao),
      expenseRepository: ExpenseRepositoryImpl(db.expensesDao),
      clock: () => DateTime(2026, 12, 14, 10),
    )..init();
    await settle();
  });

  tearDown(() async {
    engine.dispose();
    await db.close();
  });

  Future<void> start({double goal = 0}) async {
    await engine.startCycle(
      budget: 100,
      start: DateTime(2026, 12, 14),
      end: DateTime(2026, 12, 23), // 10 días
      mode: CompensationMode.soft,
      savingsGoal: goal,
    );
    await settle();
  }

  test('sin meta no hay avance', () async {
    await start();
    expect(engine.goalProgress, isNull);
    expect(engine.summary?.todayQuota, 10);
  });

  test('con meta baja la cuota y se ve el avance del primer día', () async {
    await start(goal: 30);
    expect(engine.cycle?.savingsGoal, 30);
    expect(engine.summary?.todayQuota, 7);

    final goal = engine.goalProgress!;
    expect(goal.perDay, 3);
    expect(goal.setAsideSoFar, 3); // hoy incluido
    expect(goal.onTrack, isTrue);
  });

  test('una meta mayor al presupuesto se ajusta a lo que hay', () async {
    await start(goal: 250);
    expect(engine.cycle?.savingsGoal, 100);
    expect(engine.summary?.todayQuota, 0);
  });
}