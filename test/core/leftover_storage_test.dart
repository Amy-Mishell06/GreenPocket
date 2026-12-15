import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/leftover_mode.dart';

/// A6.2: el destino del sobrante se guarda con el ciclo (esquema v6).
void main() {
  test('el esquema va en la versión 6 o más', () {
    final db = AppDatabase(NativeDatabase.memory());
    expect(db.schemaVersion, greaterThanOrEqualTo(6));
    db.close();
  });

  for (final mode in LeftoverMode.values) {
    test('guarda y lee el ciclo con ${mode.name}', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = BudgetRepositoryImpl(db.cyclesDao);

      await repo.startCycle(BudgetCycle(
        id: 'ciclo-${mode.name}',
        budget: 100,
        startDate: DateTime(2026, 12, 14),
        endDate: DateTime(2026, 12, 20),
        leftover: mode,
      ));

      final saved = await repo.watchActiveCycle().first;
      expect(saved?.leftover, mode);
      await db.close();
    });
  }
}