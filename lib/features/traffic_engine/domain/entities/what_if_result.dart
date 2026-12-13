import 'compensation_plan.dart';
import 'cycle_summary.dart';
import 'traffic_status.dart';

/// Resultado de simular un gasto hipotético antes de comprar.
class WhatIfResult {
  final double amount;
  final CycleSummary before;
  final CycleSummary after;

  /// Planes de compensación si la compra deja déficit (vacío si no).
  final List<CompensationPlan> plans;

  const WhatIfResult({
    required this.amount,
    required this.before,
    required this.after,
    required this.plans,
  });

  bool get statusChanged => before.status != after.status;

  /// true si la compra empeora el semáforo hasta [level] o más.
  bool crosses(TrafficStatus level) =>
      before.status.severity < level.severity &&
      after.status.severity >= level.severity;
}
