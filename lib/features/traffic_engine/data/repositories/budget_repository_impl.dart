import '../../../../core/database/daos/cycles_dao.dart';
import '../../domain/entities/budget_cycle.dart';
import '../../domain/entities/commitment.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/repositories/i_budget_repository.dart';
import '../models/cycle_model.dart';

/// Implementación local (Drift). El DAO actúa como BudgetLocalDataSource.
class BudgetRepositoryImpl implements IBudgetRepository {
  final CyclesDao _dao;

  BudgetRepositoryImpl(this._dao);

  @override
  Stream<BudgetCycle?> watchActiveCycle() =>
      _dao.watchActiveCycle().map((row) => row?.toEntity());

  @override
  Future<void> startCycle(BudgetCycle cycle, {List<Commitment> commitments = const []}) =>
      _dao.startNewCycle(
        cycle.toCompanion(),
        [for (final c in commitments) c.toCompanion(cycle.id)],
      );

  @override
  Stream<List<Commitment>> watchCommitments(String cycleId) => _dao
      .watchCommitments(cycleId)
      .map((rows) => [for (final r in rows) r.toEntity()]);

  @override
  Future<void> changeCompensationMode(String cycleId, CompensationMode mode) =>
      _dao.updateCompensationMode(cycleId, mode.name);
}