import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables.dart';

part 'cycles_dao.g.dart';

@DriftAccessor(tables: [BudgetCycles])
class CyclesDao extends DatabaseAccessor<AppDatabase> with _$CyclesDaoMixin {
  CyclesDao(super.attachedDatabase);

  /// Ciclo activo más reciente (o null si el usuario aún no configura uno).
  Stream<CycleRow?> watchActiveCycle() {
    final query = select(budgetCycles)
      ..where((c) => c.isActive.equals(true) & c.deletedAt.isNull())
      ..orderBy([(c) => OrderingTerm.desc(c.createdAt)])
      ..limit(1);
    return query.watchSingleOrNull();
  }

  /// Desactiva los ciclos anteriores y guarda el nuevo como activo.
  Future<void> startNewCycle(BudgetCyclesCompanion cycle) {
    return transaction(() async {
      await (update(budgetCycles)..where((c) => c.isActive.equals(true))).write(
        BudgetCyclesCompanion(
          isActive: const Value(false),
          updatedAt: Value(DateTime.now()),
          isSynced: const Value(false),
        ),
      );
      await into(budgetCycles).insertOnConflictUpdate(cycle);
    });
  }

  Future<void> updateCompensationMode(String cycleId, String mode) {
    return (update(budgetCycles)..where((c) => c.id.equals(cycleId))).write(
      BudgetCyclesCompanion(
        compensationMode: Value(mode),
        updatedAt: Value(DateTime.now()),
        isSynced: const Value(false),
      ),
    );
  }

  // ---- Para la sincronización con Supabase (pendiente, ver docs/04) ----

  Future<List<CycleRow>> getUnsynced() =>
      (select(budgetCycles)..where((c) => c.isSynced.equals(false))).get();

  Future<void> markSynced(List<String> ids) =>
      (update(budgetCycles)..where((c) => c.id.isIn(ids)))
          .write(const BudgetCyclesCompanion(isSynced: Value(true)));
}