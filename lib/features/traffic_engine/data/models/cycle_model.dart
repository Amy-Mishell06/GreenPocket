import 'package:drift/drift.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/budget_cycle.dart';
import '../../domain/entities/commitment.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/entities/leftover_mode.dart';
import '../../domain/entities/user_profile.dart';

/// Mapeo entre la fila de Drift y la entidad de dominio (ADR-002).
extension CycleRowMapper on CycleRow {
  BudgetCycle toEntity() => BudgetCycle(
        id: id,
        budget: MoneyFormatter.fromCents(budgetCents),
        startDate: startDate,
        endDate: endDate,
        mode: CompensationMode.fromKey(compensationMode),
        profile: UserProfile.fromKey(profile),
        reserved: MoneyFormatter.fromCents(reservedCents),
        leftover: LeftoverMode.fromKey(leftoverMode),
        savingsGoal: MoneyFormatter.fromCents(savingsGoalCents),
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
      profile: Value(profile?.name),
      reservedCents: Value(MoneyFormatter.toCents(reserved)),
      leftoverMode: Value(leftover.name),
      savingsGoalCents: Value(MoneyFormatter.toCents(savingsGoal)),
      isActive: const Value(true),
      createdAt: Value(now),
      updatedAt: Value(now),
      isSynced: const Value(false),
    );
  }
}

extension CommitmentRowMapper on CommitmentRow {
  Commitment toEntity() => Commitment(
        id: id,
        title: title,
        amount: MoneyFormatter.fromCents(amountCents),
        frequency: CommitmentFrequency.fromKey(frequency),
        timesPerWeek: timesPerWeek,
        iconKey: iconKey,
      );
}

extension CommitmentMapper on Commitment {
  CycleCommitmentsCompanion toCompanion(String cycleId) {
    final now = DateTime.now();
    return CycleCommitmentsCompanion.insert(
      id: id,
      cycleId: cycleId,
      title: title,
      amountCents: MoneyFormatter.toCents(amount),
      isDaily: Value(isDaily),
      frequency: Value(frequency.name),
      timesPerWeek: Value(timesPerWeek),
      iconKey: Value(iconKey),
      createdAt: Value(now),
      updatedAt: Value(now),
      isSynced: const Value(false),
    );
  }
}