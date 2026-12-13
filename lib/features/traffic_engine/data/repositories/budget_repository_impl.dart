import '../../../../core/database/daos/cycles_dao.dart';
import '../../domain/entities/budget_cycle.dart';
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
  Future<void> startCycle(BudgetCycle cycle) =>
      _dao.startNewCycle(cycle.toCompanion());

  @override
  Future<void> changeCompensationMode(String cycleId, CompensationMode mode) =>
      _dao.updateCompensationMode(cycleId, mode.name);
}