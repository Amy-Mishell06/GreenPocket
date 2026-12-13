/// Extrae el TOTAL de un recibo a partir del texto que devuelve el OCR
/// (ML Kit on-device, ADR-003). Dart puro para poder probarlo sin cámara.
class ReceiptTotalExtractor {
  const ReceiptTotalExtractor();

  /// Montos con 2 decimales: "12.50", "12,50", "1.234,56", "1,234.56".
  static final _money =
      RegExp(r'\d{1,3}(?:[.,]\d{3})*[.,]\d{2}(?!\d)|\d+[.,]\d{2}(?!\d)');

  /// Palabras que indican que la línea es el total a pagar.
  static final _totalKeyword = RegExp(r'\b(TOTAL|A PAGAR|IMPORTE)\b');

  /// Líneas que contienen "TOTAL" pero NO son el total final.
  static final _notFinalTotal = RegExp(
    r'SUB\s*-?\s*TOTAL|TOTAL\s+(IVA|DESCUENTO|DSCTO|SIN\s+IMPUESTOS?|ITEMS?|ARTICULOS?|UNIDADES|CANT)',
  );

  /// [lines] son las líneas del recibo en orden (de arriba hacia abajo).
  double? extract(List<String> lines) {
    final normalized = lines.map(_normalize).toList();

    // Recorremos de abajo hacia arriba: el total final suele estar al final.
    for (var i = normalized.length - 1; i >= 0; i--) {
      final line = normalized[i];
      if (!_totalKeyword.hasMatch(line) || _notFinalTotal.hasMatch(line)) {
        continue;
      }

      final onLine = _amountsIn(line);
      if (onLine.isNotEmpty) return onLine.last;

      // A veces el OCR separa la etiqueta y el monto en líneas distintas.
      for (var j = i + 1; j < normalized.length && j <= i + 2; j++) {
        final next = _amountsIn(normalized[j]);
        if (next.isNotEmpty) return next.first;
      }
    }

    // Respaldo: el monto más alto del recibo.
    final all = normalized.expand(_amountsIn).toList();
    if (all.isEmpty) return null;
    all.sort();
    return all.last;
  }

  /// Atajo para cuando se tiene todo el texto en un solo String.
  double? extractFromText(String text) => extract(text.split('\n'));

  List<double> _amountsIn(String line) => _money
      .allMatches(line)
      .map((m) => _parseMoney(m.group(0)!))
      .whereType<double>()
      .toList();

  double? _parseMoney(String raw) {
    final cleaned = raw;
    // El último separador es el decimal; los demás son de miles.
    final lastSep = cleaned.lastIndexOf(RegExp(r'[.,]'));
    if (lastSep < 0) return double.tryParse(cleaned);
    final integer = cleaned.substring(0, lastSep).replaceAll(RegExp(r'[.,]'), '');
    final decimals = cleaned.substring(lastSep + 1);
    return double.tryParse('$integer.$decimals');
  }

  String _normalize(String line) {
    const accents = {'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U'};
    var upper = line.toUpperCase();
    accents.forEach((k, v) => upper = upper.replaceAll(k, v));
    // Errores típicos del OCR: "TOTAL:" "TOTAL$" "T0TAL".
    return upper.replaceAll('T0TAL', 'TOTAL').replaceAll(RegExp(r'[:$]'), ' ');
  }
}