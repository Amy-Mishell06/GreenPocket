import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/cycles_dao.dart';
import 'daos/expenses_dao.dart';
import 'daos/leak_zones_dao.dart';
import 'tables.dart';

part 'app_database.g.dart';

/// Base de datos local: única fuente de verdad de la app (ADR-001).
///
/// El archivo `app_database.g.dart` se genera con:
///   dart run build_runner build --delete-conflicting-outputs
@DriftDatabase(
  tables: [BudgetCycles, Expenses, LeakZones, CycleCommitments],
  daos: [CyclesDao, ExpensesDao, LeakZonesDao],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] permite inyectar una base en memoria en pruebas.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'greenpocket'));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      // v2: perfil del usuario en cada ciclo.
      if (from < 2) await m.addColumn(budgetCycles, budgetCycles.profile);
      // v3: compromisos fijos apartados al iniciar el ciclo.
      if (from < 3) {
        await m.addColumn(budgetCycles, budgetCycles.reservedCents);
        await m.createTable(cycleCommitments);
      }
      // v4: ingresos además de gastos (A5).
      if (from < 4) await m.addColumn(expenses, expenses.kind);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
