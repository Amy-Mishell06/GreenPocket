import 'package:drift/drift.dart';

import '../../../../core/database/daos/expenses_dao.dart';
import '../../../../core/session/owner_scope.dart';
import '../../domain/entities/expense.dart';
import '../../domain/repositories/i_expense_repository.dart';
import '../models/expense_model.dart';

/// Implementación local (Drift). El DAO actúa como ExpenseLocalDataSource.
/// Cada gasto nuevo se guarda con la cuenta con sesión ([OwnerScope], A8).
class ExpenseRepositoryImpl implements IExpenseRepository {
  final ExpensesDao _dao;
  final OwnerScope _scope;

  ExpenseRepositoryImpl(this._dao, {OwnerScope? scope})
    : _scope = scope ?? OwnerScope();

  @override
  Stream<List<Expense>> watchExpenses(String cycleId) => _dao
      .watchByCycle(cycleId)
      .map((rows) => rows.map((r) => r.toEntity()).toList());

  @override
  Stream<List<Expense>> watchSince(DateTime since) => _scope.watch(
    (ownerId) => _dao
        .watchSince(since, ownerId: ownerId)
        .map((rows) => rows.map((r) => r.toEntity()).toList()),
  );

  @override
  Future<void> addExpense(Expense expense) =>
      _dao.insertExpense(
        expense.toCompanion().copyWith(ownerId: Value(_scope.ownerId)),
      );

  @override
  Future<void> deleteExpense(String id) => _dao.softDelete(id);

  @override
  Future<void> restoreExpense(String id) => _dao.restore(id);

  @override
  Future<List<Expense>> getMarginBreakersWithLocation({
    DateTime? since,
  }) async =>
      (await _dao.getMarginBreakersWithLocation(
        since: since,
        ownerId: _scope.ownerId,
      ))
          .map((r) => r.toEntity())
          .toList();
}