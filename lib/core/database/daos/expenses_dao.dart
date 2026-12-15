import 'package:drift/drift.dart';

import '../app_database.dart';
import '../owner_filter.dart';
import '../tables.dart';

part 'expenses_dao.g.dart';

@DriftAccessor(tables: [Expenses])
class ExpensesDao extends DatabaseAccessor<AppDatabase>
    with _$ExpensesDaoMixin {
  ExpensesDao(super.attachedDatabase);

  /// Gastos del ciclo (sin borrados), del más reciente al más antiguo.
  Stream<List<ExpenseRow>> watchByCycle(String cycleId) {
    final query = select(expenses)
      ..where((e) => e.cycleId.equals(cycleId) & e.deletedAt.isNull())
      ..orderBy([(e) => OrderingTerm.desc(e.spentAt)]);
    return query.watch();
  }

  /// Movimientos de todos los ciclos desde [since] (estadísticas, C11).
  /// Solo los de [ownerId]; null = datos sin cuenta (A8).
  Stream<List<ExpenseRow>> watchSince(DateTime since, {String? ownerId}) {
    final query = select(expenses)
      ..where(
        (e) =>
            e.spentAt.isBiggerOrEqualValue(since) &
            e.deletedAt.isNull() &
            ownedBy(e.ownerId, ownerId),
      )
      ..orderBy([(e) => OrderingTerm.desc(e.spentAt)]);
    return query.watch();
  }

  Future<void> insertExpense(ExpensesCompanion expense) =>
      into(expenses).insert(expense);

  /// Borrado lógico: se conserva la fila para poder sincronizar el borrado.
  Future<void> softDelete(String id) {
    final now = DateTime.now();
    return (update(expenses)..where((e) => e.id.equals(id))).write(
      ExpensesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        isSynced: const Value(false),
      ),
    );
  }

  /// Deshace un borrado lógico (botón "Deshacer" del SnackBar).
  Future<void> restore(String id) {
    return (update(expenses)..where((e) => e.id.equals(id))).write(
      ExpensesCompanion(
        deletedAt: const Value(null),
        updatedAt: Value(DateTime.now()),
        isSynced: const Value(false),
      ),
    );
  }

  /// Gastos que rompieron el margen y tienen ubicación (Zonas de Fuga).
  /// Con [since], solo los registrados desde esa fecha (A2).
  /// Solo los de [ownerId]; null = datos sin cuenta (A8).
  Future<List<ExpenseRow>> getMarginBreakersWithLocation({
    DateTime? since,
    String? ownerId,
  }) {
    return (select(expenses)..where((e) {
          var condition =
              e.brokeMargin.equals(true) &
              e.latitude.isNotNull() &
              e.longitude.isNotNull() &
              e.deletedAt.isNull() &
              ownedBy(e.ownerId, ownerId);
          if (since != null) {
            condition = condition & e.spentAt.isBiggerOrEqualValue(since);
          }
          return condition;
        }))
        .get();
  }

  // ---- Para la sincronización con Supabase (SyncWorker, ver docs/04) ----

  Future<List<ExpenseRow>> getUnsynced() =>
      (select(expenses)..where((e) => e.isSynced.equals(false))).get();

  Future<void> markSynced(List<String> ids) =>
      (update(expenses)..where((e) => e.id.isIn(ids))).write(
        const ExpensesCompanion(isSynced: Value(true)),
      );
}