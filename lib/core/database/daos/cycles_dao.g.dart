// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cycles_dao.dart';

// ignore_for_file: type=lint
mixin _$CyclesDaoMixin on DatabaseAccessor<AppDatabase> {
  $BudgetCyclesTable get budgetCycles => attachedDatabase.budgetCycles;
  $CycleCommitmentsTable get cycleCommitments =>
      attachedDatabase.cycleCommitments;
  CyclesDaoManager get managers => CyclesDaoManager(this);
}

class CyclesDaoManager {
  final _$CyclesDaoMixin _db;
  CyclesDaoManager(this._db);
  $$BudgetCyclesTableTableManager get budgetCycles =>
      $$BudgetCyclesTableTableManager(_db.attachedDatabase, _db.budgetCycles);
  $$CycleCommitmentsTableTableManager get cycleCommitments =>
      $$CycleCommitmentsTableTableManager(
        _db.attachedDatabase,
        _db.cycleCommitments,
      );
}
