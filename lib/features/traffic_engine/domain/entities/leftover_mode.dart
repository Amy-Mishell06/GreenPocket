/// Qué pasa con lo que sobra de un día (A6). Se elige una vez al crear el ciclo.
enum LeftoverMode {
  savings(
    'Al Ahorro Base',
    'Lo que no gastas queda guardado como colchón para los días difíciles.',
  ),
  nextDays(
    'A los días que quedan',
    'Lo que no gastas se reparte y sube tu cuota de los próximos días.',
  );

  const LeftoverMode(this.label, this.description);

  final String label;
  final String description;

  static LeftoverMode fromKey(String? key) => LeftoverMode.values
      .firstWhere((m) => m.name == key, orElse: () => LeftoverMode.savings);
}