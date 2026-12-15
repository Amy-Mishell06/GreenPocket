import '../../../../core/database/daos/expenses_dao.dart';
import '../../domain/entities/expense.dart';
import '../../domain/repositories/i_expense_repository.dart';
import '../models/expense_model.dart';

/// Implementación local (Drift). El DAO actúa como ExpenseLocalDataSource.
class ExpenseRepositoryImpl implements IExpenseRepository {
  final ExpensesDao _dao;

  ExpenseRepositoryImpl(this._dao);

  @override
  Stream<List<Expense>> watchExpenses(String cycleId) => _dao
      .watchByCycle(cycleId)
      .map((rows) => rows.map((r) => r.toEntity()).toList());

  @override
  Future<void> addExpense(Expense expense) =>
      _dao.insertExpense(expense.toCompanion());

  @override
  Future<void> deleteExpense(String id) => _dao.softDelete(id);

  @override
  Future<void> restoreExpense(String id) => _dao.restore(id);

  @override
  Future<List<Expense>> getMarginBreakersWithLocation({
    DateTime? since,
  }) async =>
      (await _dao.getMarginBreakersWithLocation(since: since))
          .map((r) => r.toEntity())
          .toList();
}
