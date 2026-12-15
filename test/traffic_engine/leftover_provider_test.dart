import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/compensation_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/leftover_mode.dart';
import 'package:green_pocket/features/traffic_engine/presentation/providers/traffic_engine_provider.dart';

/// A6.3: el provider crea el ciclo con el destino del sobrante elegido.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 50));

void main() {
  Future<TrafficEngineProvider> engineWith(AppDatabase db) async {
    final engine = TrafficEngineProvider(
      budgetRepository: BudgetRepositoryImpl(db.cyclesDao),
      expenseRepository: ExpenseRepositoryImpl(db.expensesDao),
      clock: () => DateTime(2026, 12, 14, 10),
    )..init();
    await settle();
    return engine;
  }

  test('sin elegir nada, el sobrante va al Ahorro Base', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final engine = await engineWith(db);

    await engine.startCycle(
      budget: 70,
      start: DateTime(2026, 12, 14),
      end: DateTime(2026, 12, 20),
      mode: CompensationMode.soft,
    );
    await settle();

    expect(engine.leftover, LeftoverMode.savings);
    engine.dispose();
    await db.close();
  });

  test('crea el ciclo que reparte el sobrante', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final engine = await engineWith(db);

    await engine.startCycle(
      budget: 70,
      start: DateTime(2026, 12, 14),
      end: DateTime(2026, 12, 20),
      mode: CompensationMode.soft,
      leftover: LeftoverMode.nextDays,
    );
    await settle();

    expect(engine.cycle?.leftover, LeftoverMode.nextDays);
    expect(engine.leftover, LeftoverMode.nextDays);
    expect(engine.summary?.todayQuota, 10); // primer día: aún no sobra nada
    engine.dispose();
    await db.close();
  });
}