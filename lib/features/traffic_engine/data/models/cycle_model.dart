import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/budget_cycle.dart';
import '../../domain/entities/compensation_mode.dart';

/// Mapeo entre la fila de Drift y la entidad de dominio (ADR-002).
extension CycleRowMapper on CycleRow {
  BudgetCycle toEntity() => BudgetCycle(
        id: id,
        budget: MoneyFormatter.fromCents(budgetCents),
        startDate: startDate,
        endDate: endDate,
        mode: CompensationMode.fromKey(compensationMode),
      );
}

extension BudgetCycleMapper on BudgetCycle {
  BudgetCyclesCompanion toCompanion() {
    final now = DateTime.now();
    return BudgetCyclesCompanion.insert(
      id: id,
      budgetCents: MoneyFormatter.toCents(budget),
      startDate: DateTime(startDate.year, startDate.month, startDate.day),
      endDate: DateTime(endDate.year, endDate.month, endDate.day),
      compensationMode: Value(mode.name),
      isActive: const Value(true),
      createdAt: Value(now),
      updatedAt: Value(now),
      isSynced: const Value(false),
    );
  }
}