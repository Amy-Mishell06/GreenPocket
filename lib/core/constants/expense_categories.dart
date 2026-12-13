/// Categorías de gasto y las palabras clave que el parser de voz/texto
/// usa para detectarlas. Dart puro (los íconos viven en presentación).
enum ExpenseCategory {
  food('Comida', [
    'almuerzo', 'desayuno', 'cena', 'merienda', 'comida', 'cafe', 'snack',
    'hamburguesa', 'pizza', 'empanada', 'jugo', 'agua', 'cola', 'colacion',
    'restaurante', 'bar', 'helado', 'pan', 'sanduche', 'sandwich',
  ]),
  transport('Transporte', [
    'bus', 'buseta', 'taxi', 'uber', 'didi', 'metro', 'pasaje', 'trole',
    'ecovia', 'gasolina', 'parqueadero', 'transporte', 'indriver',
  ]),
  leisure('Ocio', [
    'cine', 'fiesta', 'juego', 'netflix', 'spotify', 'salida', 'discoteca',
    'concierto', 'videojuego', 'streaming', 'farra',
  ]),
  study('Estudios', [
    'copias', 'copia', 'impresion', 'impresiones', 'libro', 'cuaderno',
    'esfero', 'materiales', 'curso', 'matricula', 'universidad',
  ]),
  health('Salud', [
    'farmacia', 'medicina', 'medicamento', 'pastillas', 'doctor', 'consulta',
    'gimnasio', 'gym',
  ]),
  other('Otros', []);

  const ExpenseCategory(this.label, this.keywords);

  final String label;
  final List<String> keywords;

  /// Convierte el texto guardado en la base de datos a la categoría.
  static ExpenseCategory fromKey(String key) => ExpenseCategory.values
      .firstWhere((c) => c.name == key, orElse: () => ExpenseCategory.other);
}