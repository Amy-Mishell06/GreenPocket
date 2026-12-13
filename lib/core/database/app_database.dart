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
  tables: [BudgetCycles, Expenses, LeakZones],
  daos: [CyclesDao, ExpensesDao, LeakZonesDao],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] permite inyectar una base en memoria en pruebas.
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'greenpocket'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}