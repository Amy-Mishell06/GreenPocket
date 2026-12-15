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
///   dart run build_runner build
@DriftDatabase(
  tables: [BudgetCycles, Expenses, LeakZones, CycleCommitments],
  daos: [CyclesDao, ExpensesDao, LeakZonesDao],
)
class AppDatabase extends _$AppDatabase {
  /// [executor] permite inyectar una base en memoria en pruebas.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'greenpocket'));

  @override
  int get schemaVersion => 8;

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
      // v5: cada fila sabe de qué cuenta es (A8).
      if (from < 5) {
        await m.addColumn(budgetCycles, budgetCycles.ownerId);
        await m.addColumn(expenses, expenses.ownerId);
        await m.addColumn(leakZones, leakZones.ownerId);
      }
      // v6: destino del sobrante de cada día (A6).
      if (from < 6) {
        await m.addColumn(budgetCycles, budgetCycles.leftoverMode);
      }
      // v7: frecuencia de cada compromiso fijo (C9) y meta de ahorro (A7).
      // v8: reparación. Hubo otra versión 7 local (A7.2, sin subir) que solo
      // agregaba la meta de ahorro; un teléfono que la corrió queda en 7 sin
      // las columnas de frecuencia. Aquí se agregan solo las que falten.
      if (from < 8) await _ensureV7Columns(m);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Columnas de la versión 7 (C9 y A7). Agrega solo las que no existan, así
  /// sirve tanto desde versiones viejas como desde una versión 7 distinta.
  Future<void> _ensureV7Columns(Migrator m) async {
    final addedFrequency = await _addIfMissing(
      m,
      cycleCommitments,
      cycleCommitments.frequency,
    );
    await _addIfMissing(m, cycleCommitments, cycleCommitments.timesPerWeek);
    if (addedFrequency) {
      await customStatement(
        "UPDATE cycle_commitments SET frequency = 'daily' WHERE is_daily = 1",
      );
    }
    await _addIfMissing(m, budgetCycles, budgetCycles.savingsGoalCents);
  }

  Future<bool> _addIfMissing(
    Migrator m,
    TableInfo<Table, dynamic> table,
    GeneratedColumn<Object> column,
  ) async {
    final info = await customSelect(
      'PRAGMA table_info(${table.actualTableName})',
    ).get();
    if (info.any((r) => r.read<String>('name') == column.name)) return false;
    await m.addColumn(table, column);
    return true;
  }

  /// A8: al iniciar sesión, lo que se creó sin cuenta pasa a [ownerId].
  /// Así no se pierde lo registrado antes de iniciar sesión.
  Future<void> claimGuestData(String ownerId) {
    final now = DateTime.now();
    return transaction(() async {
      await (update(budgetCycles)..where((t) => t.ownerId.isNull())).write(
        BudgetCyclesCompanion(
          ownerId: Value(ownerId),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
      await (update(expenses)..where((t) => t.ownerId.isNull())).write(
        ExpensesCompanion(
          ownerId: Value(ownerId),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
      await (update(leakZones)..where((t) => t.ownerId.isNull())).write(
        LeakZonesCompanion(
          ownerId: Value(ownerId),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
    });
  }
}