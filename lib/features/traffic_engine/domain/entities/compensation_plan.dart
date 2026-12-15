import 'compensation_mode.dart';

/// Plan para recuperar un déficit en los próximos días.
class CompensationPlan {
  final CompensationMode mode;

  /// Total a recuperar.
  final double deficit;

  /// Cuánto hay que gastar de menos en cada día afectado.
  final double dailyCut;

  /// Cuántos días dura el recorte.
  final int daysAffected;

  /// Cuánto queda para gastar en cada uno de esos días
  /// (cuota diaria planificada menos el recorte, nunca negativo).
  final double dailyAllowance;

  const CompensationPlan({
    required this.mode,
    required this.deficit,
    required this.dailyCut,
    required this.daysAffected,
    required this.dailyAllowance,
  });
}