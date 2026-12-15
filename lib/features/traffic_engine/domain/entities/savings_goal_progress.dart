/// Avance de la meta de ahorro del ciclo (A7). Lo calcula TrackSavingsGoal.
class SavingsGoalProgress {
  /// Meta del ciclo ("quiero ahorrar $200").
  final double goal;

  /// Cuánto se aparta cada día para llegar a la meta.
  final double perDay;

  /// Lo apartado desde el primer día hasta hoy incluido.
  final double setAsideSoFar;

  /// Parte de la meta que ya se gastó por pasarse del presupuesto libre.
  final double spentFromGoal;

  /// Ahorro Base que se suma encima de la meta (0 si el sobrante se reparte).
  final double extra;

  const SavingsGoalProgress({
    required this.goal,
    required this.perDay,
    required this.setAsideSoFar,
    required this.spentFromGoal,
    required this.extra,
  });

  /// Avance de 0 a 1 según los días que ya pasaron.
  double get ratio => goal <= 0 ? 0 : (setAsideSoFar / goal).clamp(0, 1).toDouble();

  /// true mientras el gasto no se haya comido parte de la meta.
  bool get onTrack => spentFromGoal <= 0.004;

  /// Lo que se ahorraría al final del ciclo si todo sigue igual.
  double get projected =>
      (goal - spentFromGoal).clamp(0, goal).toDouble() + extra;
}