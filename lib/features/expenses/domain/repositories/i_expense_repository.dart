import '../entities/expense.dart';

abstract class IExpenseRepository {
  /// Gastos del ciclo, del más reciente al más antiguo.
  Stream<List<Expense>> watchExpenses(String cycleId);

  /// Movimientos de todos los ciclos desde [since] (estadísticas, C11).
  Stream<List<Expense>> watchSince(DateTime since);

  Future<void> addExpense(Expense expense);

  /// Borrado lógico (para poder sincronizarlo después).
  Future<void> deleteExpense(String id);

  /// Revierte [deleteExpense].
  Future<void> restoreExpense(String id);

  /// Gastos que rompieron el margen y tienen ubicación.
  /// Con [since], solo los registrados desde esa fecha (A2).
  Future<List<Expense>> getMarginBreakersWithLocation({DateTime? since});
}
