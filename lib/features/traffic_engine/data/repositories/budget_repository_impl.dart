import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/database/daos/cycles_dao.dart';
import '../../../../core/session/owner_scope.dart';
import '../../domain/entities/budget_cycle.dart';
import '../../domain/entities/commitment.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/repositories/i_budget_repository.dart';
import '../models/cycle_model.dart';

/// Implementación local (Drift). El DAO actúa como BudgetLocalDataSource.
/// Solo lee y guarda ciclos de la cuenta con sesión ([OwnerScope], A8).
class BudgetRepositoryImpl implements IBudgetRepository {
  final CyclesDao _dao;
  final OwnerScope _scope;

  BudgetRepositoryImpl(this._dao, {OwnerScope? scope})
    : _scope = scope ?? OwnerScope();

  @override
  Stream<BudgetCycle?> watchActiveCycle() => _scope.watch(
    (ownerId) => _dao
        .watchActiveCycle(ownerId: ownerId)
        .map((row) => row?.toEntity()),
  );

  @override
  Future<void> startCycle(BudgetCycle cycle, {List<Commitment> commitments = const []}) {
    final ownerId = _scope.ownerId;
    return _dao.startNewCycle(
      cycle.toCompanion().copyWith(ownerId: Value(ownerId)),
      [for (final c in commitments) c.toCompanion(cycle.id)],
      ownerId,
    );
  }

  @override
  Future<void> updateCycle(BudgetCycle cycle, {List<Commitment> commitments = const []}) {
    final row = cycle.toCompanion();
    return _dao.updateCycle(
      cycle.id,
      BudgetCyclesCompanion(
        budgetCents: row.budgetCents,
        endDate: row.endDate,
        compensationMode: row.compensationMode,
        profile: row.profile,
        reservedCents: row.reservedCents,
        leftoverMode: row.leftoverMode,
        savingsGoalCents: row.savingsGoalCents,
      ),
      [for (final c in commitments) c.toCompanion(cycle.id)],
    );
  }

  @override
  Stream<List<Commitment>> watchCommitments(String cycleId) => _dao
      .watchCommitments(cycleId)
      .map((rows) => [for (final r in rows) r.toEntity()]);

  @override
  Future<void> changeCompensationMode(String cycleId, CompensationMode mode) =>
      _dao.updateCompensationMode(cycleId, mode.name);
}