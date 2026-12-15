import '../entities/budget_cycle.dart';
import '../entities/commitment.dart';
import '../entities/compensation_mode.dart';

/// Contrato del ciclo de presupuesto. La implementación usa Drift (ADR-001).
abstract class IBudgetRepository {
  /// Emite el ciclo activo cada vez que cambia (null si no hay ninguno).
  Stream<BudgetCycle?> watchActiveCycle();

  /// Crea un nuevo ciclo con sus compromisos fijos y lo deja como activo.
  Future<void> startCycle(BudgetCycle cycle, {List<Commitment> commitments = const []});

  /// Cambia el monto, la fecha de fin, los ajustes y los compromisos de un
  /// ciclo que ya existe, sin tocar sus gastos (C8).
  Future<void> updateCycle(BudgetCycle cycle, {List<Commitment> commitments = const []});

  /// Compromisos fijos del ciclo [cycleId].
  Stream<List<Commitment>> watchCommitments(String cycleId);

  Future<void> changeCompensationMode(String cycleId, CompensationMode mode);
}