/// Estrategias del Motor de Compensación Flexible.
enum CompensationMode {
  soft('Suave', 'Reparte el déficit entre todos los días que quedan.'),
  express('Express', 'Recupera el equilibrio en 48–72 horas.'),
  weekend('Fin de semana', 'Protege lunes a viernes y recorta el ocio del fin de semana.');

  const CompensationMode(this.label, this.description);

  final String label;
  final String description;

  static CompensationMode fromKey(String key) => CompensationMode.values
      .firstWhere((m) => m.name == key, orElse: () => CompensationMode.soft);
}