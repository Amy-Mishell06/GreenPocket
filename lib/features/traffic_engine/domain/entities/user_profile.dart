import 'compensation_mode.dart';

/// Perfil del usuario: personaliza los valores sugeridos al crear un ciclo
/// (duración, montos rápidos y plan de compensación). Ver
/// `docs/05_PERFILES.md`.
///
/// Solo sugiere: el usuario puede cambiar cualquier valor antes de empezar.
enum UserProfile {
  student(
    label: 'Universitario',
    subtitle: 'Mesada, transporte y comida diaria',
    cycleDays: [7, 15],
    defaultDays: 15,
    suggestedBudgets: [45, 75, 100],
    defaultMode: CompensationMode.soft,
  ),
  professional(
    label: 'Profesional',
    subtitle: 'Quincena, sueldo mensual y salidas',
    cycleDays: [15, 30],
    defaultDays: 30,
    suggestedBudgets: [200, 350, 500],
    defaultMode: CompensationMode.weekend,
  ),

  /// Con ingresos variables no se sugieren montos: el usuario escribe el suyo.
  freelance(
    label: 'Independiente',
    subtitle: 'Ingresos variables por proyecto o semana',
    // 30 = mensual, para quien cobra un sueldo fijo al mes.
    cycleDays: [10, 14, 30],
    defaultDays: 14,
    suggestedBudgets: [],
    defaultMode: CompensationMode.express,
  );

  const UserProfile({
    required this.label,
    required this.subtitle,
    required this.cycleDays,
    required this.defaultDays,
    required this.suggestedBudgets,
    required this.defaultMode,
  });

  final String label;
  final String subtitle;

  /// Duraciones sugeridas en días, de menor a mayor.
  final List<int> cycleDays;
  final int defaultDays;

  /// Montos rápidos en dólares (vacío = solo monto libre).
  final List<double> suggestedBudgets;
  final CompensationMode defaultMode;

  /// null si [key] no es un perfil conocido (ciclos creados antes de los perfiles).
  static UserProfile? fromKey(String? key) {
    for (final p in UserProfile.values) {
      if (p.name == key) return p;
    }
    return null;
  }
}
