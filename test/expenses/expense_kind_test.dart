import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/constants/expense_categories.dart';
import 'package:green_pocket/features/expenses/domain/entities/expense.dart';

/// A5.1: los movimientos pueden ser gastos o ingresos.
void main() {
  Expense movement({ExpenseKind? kind}) => Expense(
        id: 'e1',
        cycleId: 'c1',
        amount: 20,
        category: ExpenseCategory.other,
        description: 'Pago de clases',
        source: ExpenseSource.manual,
        spentAt: DateTime(2026, 12, 14),
        kind: kind ?? ExpenseKind.expense,
      );

  test('un movimiento es gasto por defecto', () {
    expect(movement().isIncome, isFalse);
  });

  test('un ingreso se marca como tal', () {
    expect(movement(kind: ExpenseKind.income).isIncome, isTrue);
  });

  test('lee el tipo guardado en la base y usa gasto si no lo reconoce', () {
    expect(ExpenseKind.fromKey('income'), ExpenseKind.income);
    expect(ExpenseKind.fromKey('expense'), ExpenseKind.expense);
    expect(ExpenseKind.fromKey('otra-cosa'), ExpenseKind.expense);
  });
}