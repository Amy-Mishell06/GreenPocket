import 'package:drift/drift.dart';

import '../../../../core/constants/expense_categories.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/expense.dart';

extension ExpenseRowMapper on ExpenseRow {
  Expense toEntity() => Expense(
    id: id,
    cycleId: cycleId,
    amount: MoneyFormatter.fromCents(amountCents),
    category: ExpenseCategory.fromKey(category),
    description: description,
    source: ExpenseSource.fromKey(source),
    spentAt: spentAt,
    latitude: latitude,
    longitude: longitude,
    brokeMargin: brokeMargin,
    kind: ExpenseKind.fromKey(kind),
  );
}

extension ExpenseMapper on Expense {
  ExpensesCompanion toCompanion() {
    final now = DateTime.now();
    return ExpensesCompanion.insert(
      id: id,
      cycleId: cycleId,
      amountCents: MoneyFormatter.toCents(amount),
      category: category.name,
      description: Value(description),
      source: Value(source.name),
      spentAt: spentAt,
      latitude: Value(latitude),
      longitude: Value(longitude),
      brokeMargin: Value(brokeMargin),
      kind: Value(kind.name),
      createdAt: Value(now),
      updatedAt: Value(now),
      isSynced: const Value(false),
    );
  }
}
