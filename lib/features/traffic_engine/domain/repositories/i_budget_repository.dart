import '../entities/budget_cycle.dart';
import '../entities/compensation_mode.dart';

/// Contrato del ciclo de presupuesto. La implementación usa Drift (ADR-001).
abstract class IBudgetRepository {
  /// Emite el ciclo activo cada vez que cambia (null si no hay ninguno).
  Stream<BudgetCycle?> watchActiveCycle();

  /// Crea un nuevo ciclo y lo deja como activo.
  Future<void> startCycle(BudgetCycle cycle);

  Future<void> changeCompensationMode(String cycleId, CompensationMode mode);
}