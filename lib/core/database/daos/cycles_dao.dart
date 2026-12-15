import 'package:drift/drift.dart';

import '../app_database.dart';
import '../owner_filter.dart';
import '../tables.dart';

part 'cycles_dao.g.dart';

@DriftAccessor(tables: [BudgetCycles, CycleCommitments])
class CyclesDao extends DatabaseAccessor<AppDatabase> with _$CyclesDaoMixin {
  CyclesDao(super.attachedDatabase);

  /// Ciclo activo más reciente (o null si el usuario aún no configura uno).
  /// [ownerId]: cuenta dueña; null = datos sin cuenta (A8).
  Stream<CycleRow?> watchActiveCycle({String? ownerId}) {
    final query = select(budgetCycles)
      ..where(
        (c) =>
            c.isActive.equals(true) &
            c.deletedAt.isNull() &
            ownedBy(c.ownerId, ownerId),
      )
      ..orderBy([(c) => OrderingTerm.desc(c.createdAt)])
      ..limit(1);
    return query.watchSingleOrNull();
  }

  /// Compromisos vigentes de un ciclo, del más caro al más barato.
  Stream<List<CommitmentRow>> watchCommitments(String cycleId) {
    final query = select(cycleCommitments)
      ..where((c) => c.cycleId.equals(cycleId) & c.deletedAt.isNull())
      ..orderBy([(c) => OrderingTerm.desc(c.amountCents)]);
    return query.watch();
  }

  /// Desactiva los ciclos anteriores y guarda el nuevo como activo, junto
  /// con sus compromisos.
  Future<void> startNewCycle(
    BudgetCyclesCompanion cycle, [
    List<CycleCommitmentsCompanion> commitments = const [],
    String? ownerId,
  ]) {
    return transaction(() async {
      // Solo se desactivan los ciclos de la misma cuenta (A8).
      await (update(budgetCycles)..where(
            (c) => c.isActive.equals(true) & ownedBy(c.ownerId, ownerId),
          ))
          .write(
        BudgetCyclesCompanion(
          isActive: const Value(false),
          updatedAt: Value(DateTime.now()),
          isSynced: const Value(false),
        ),
      );
      await into(budgetCycles).insertOnConflictUpdate(cycle);
      await batch((b) => b.insertAll(cycleCommitments, commitments));
    });
  }

  /// Cambia el ciclo [cycleId] sin tocar sus gastos (C8): actualiza los
  /// datos del ciclo y reemplaza sus compromisos. Los anteriores quedan con
  /// borrado lógico para que la sincronización también los quite.
  Future<void> updateCycle(
    String cycleId,
    BudgetCyclesCompanion changes,
    List<CycleCommitmentsCompanion> commitments,
  ) {
    final now = DateTime.now();
    return transaction(() async {
      await (update(budgetCycles)..where((c) => c.id.equals(cycleId))).write(
        changes.copyWith(updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(cycleCommitments)..where(
            (c) => c.cycleId.equals(cycleId) & c.deletedAt.isNull(),
          ))
          .write(
        CycleCommitmentsCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
      await batch((b) => b.insertAll(cycleCommitments, commitments));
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

  // ---- Para la sincronización con Supabase (SyncWorker, ver docs/04) ----

  Future<List<CycleRow>> getUnsynced() =>
      (select(budgetCycles)..where((c) => c.isSynced.equals(false))).get();

  Future<void> markSynced(List<String> ids) =>
      (update(budgetCycles)..where((c) => c.id.isIn(ids)))
          .write(const BudgetCyclesCompanion(isSynced: Value(true)));
}