class OcrLine {
  final String text;
  final double top;
  final double bottom;
  final double left;
  final double right;

  const OcrLine(
    this.text, {
    required this.top,
    required this.bottom,
    required this.left,
    required this.right,
  });

  double get height => (bottom - top).abs() < 1 ? 1 : (bottom - top).abs();
  double get centerY => (top + bottom) / 2;
}

/// Extrae el TOTAL de un recibo a partir del texto que devuelve el OCR
/// (ML Kit on-device, ADR-003). Dart puro para poder probarlo sin cámara.
class ReceiptTotalExtractor {
  const ReceiptTotalExtractor();

  /// Montos con 2 decimales: "12.50", "12,50", "1.234,56", "1,234.56".
  static final _money =
      RegExp(r'\d{1,3}(?:[.,]\d{3})*[.,]\d{2}(?!\d)|\d+[.,]\d{2}(?!\d)');

  /// Frases que casi seguro son el total final (prioridad alta).
  static final _strongTotal = RegExp(
    r'VALOR\s+TOTAL|TOTAL\s+A\s+PAGAR|IMPORTE\s+TOTAL|TOTAL\s+(USD|US|DOLARES)|TOTAL\s+FACTURA|TOTAL\s+VENTA|TOTAL\s+PAGADO|TOTAL\s+GENERAL|NETO\s+A\s+PAGAR',
  );

  /// Palabras que indican un total (prioridad normal).
  static final _totalKeyword = RegExp(r'\b(TOTAL|A\s+PAGAR|IMPORTE)\b');

  /// Líneas que contienen "TOTAL" pero NO son el total final.
  static final _notFinalTotal = RegExp(
    r'SUB\s*-?\s*TOTAL|TOTAL\s+(IVA|DESCUENTO|DSCTO|DESC|SIN\s+IMPUESTOS?|ITEMS?|ARTICULOS?|UNIDADES|CANT|PROPINA|ICE)',
  );

  /// Líneas cuyo monto nunca es el total: lo que entregó el cliente,
  /// el vuelto y los datos del pago.
  static final _excluded = RegExp(
    r'\b(CAMBIO|VUELTO|EFECTIVO|RECIBIDO|ENTREGADO|PAGO\s+CON|TARJETA|SALDO|PROPINA)\b',
  );

  /// Líneas leídas en orden (de arriba hacia abajo), sin posición.
  /// Se usa en las pruebas y cuando no hay coordenadas.
  double? extract(List<String> lines) => extractLines([
        for (var i = 0; i < lines.length; i++)
          OcrLine(lines[i], top: i * 20.0, bottom: i * 20.0 + 16, left: 0, right: 100),
      ]);

  /// Atajo para cuando se tiene todo el texto en un solo String.
  double? extractFromText(String text) => extract(text.split('\n'));

  /// Versión principal: usa la posición de cada línea en la foto.
  double? extractLines(List<OcrLine> raw) {
    final lines = [
      for (final l in raw)
        OcrLine(_normalize(l.text), top: l.top, bottom: l.bottom, left: l.left, right: l.right),
    ]..sort((a, b) => a.top.compareTo(b.top));

    // 1) Etiquetas de total, de la más confiable a la menos y, a igual
    //    confianza, de abajo hacia arriba (el total final suele ir al final).
    final labels = <(OcrLine, int)>[];
    for (final line in lines) {
      if (_notFinalTotal.hasMatch(line.text) || _excluded.hasMatch(line.text)) continue;
      if (_strongTotal.hasMatch(line.text)) {
        labels.add((line, 2));
      } else if (_totalKeyword.hasMatch(line.text)) {
        labels.add((line, 1));
      }
    }
    labels.sort((a, b) {
      final byScore = b.$2.compareTo(a.$2);
      return byScore != 0 ? byScore : b.$1.top.compareTo(a.$1.top);
    });

    for (final (label, _) in labels) {
      final amount = _amountForLabel(label, lines);
      if (amount != null) return amount;
    }

    // 2) Respaldo: el monto más alto, sin contar efectivo, vuelto, etc.
    final excludedRows = lines.where((l) => _excluded.hasMatch(l.text)).toList();
    final candidates = <double>[];
    for (final line in lines) {
      if (_excluded.hasMatch(line.text)) continue;
      if (excludedRows.any((ex) => _sameRow(ex, line))) continue;
      candidates.addAll(_amountsIn(line.text));
    }
    if (candidates.isEmpty) return null;
    candidates.sort();
    return candidates.last;
  }

  /// Busca el monto de una etiqueta: en la misma línea, en la misma fila
  /// (a la derecha) o en las 2 líneas de abajo.
  double? _amountForLabel(OcrLine label, List<OcrLine> lines) {
    final onLine = _amountsIn(label.text);
    if (onLine.isNotEmpty) return onLine.last;

    // Misma fila, a la derecha: el más cercano a la etiqueta.
    final sameRow = lines
        .where((l) =>
            !identical(l, label) &&
            _sameRow(label, l) &&
            l.left >= label.left &&
            !_excluded.hasMatch(l.text) &&
            _amountsIn(l.text).isNotEmpty)
        .toList()
      ..sort((a, b) => a.left.compareTo(b.left));
    if (sameRow.isNotEmpty) return _amountsIn(sameRow.first.text).last;

    // Justo debajo (algunos recibos ponen el monto en la línea siguiente).
    final below = lines
        .where((l) =>
            l.top > label.centerY &&
            l.top - label.bottom <= label.height * 2.5 &&
            !_excluded.hasMatch(l.text) &&
            !_totalKeyword.hasMatch(l.text) &&
            _amountsIn(l.text).isNotEmpty)
        .toList();
    if (below.isNotEmpty) return _amountsIn(below.first.text).first;

    return null;
  }

  /// Dos líneas están en la misma fila si sus centros casi coinciden.
  bool _sameRow(OcrLine a, OcrLine b) {
    final tolerance = (a.height < b.height ? a.height : b.height) * 0.6;
    return (a.centerY - b.centerY).abs() <= tolerance;
  }

  List<double> _amountsIn(String line) => _money
      .allMatches(line)
      .map((m) => _parseMoney(m.group(0)!))
      .whereType<double>()
      .toList();

  double? _parseMoney(String raw) {
    // El último separador es el decimal; los demás son de miles.
    final lastSep = raw.lastIndexOf(RegExp(r'[.,]'));
    if (lastSep < 0) return double.tryParse(raw);
    final integer = raw.substring(0, lastSep).replaceAll(RegExp(r'[.,]'), '');
    final decimals = raw.substring(lastSep + 1);
    return double.tryParse('$integer.$decimals');
  }

  String _normalize(String line) {
    const accents = {'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U'};
    var upper = line.toUpperCase();
    accents.forEach((k, v) => upper = upper.replaceAll(k, v));
    return upper
        // Errores típicos del OCR: "T0TAL", "TOTAL:", "TOTAL$", "12. 50".
        .replaceAll('T0TAL', 'TOTAL')
        .replaceAll(RegExp(r'[:$]'), ' ')
        .replaceAllMapped(RegExp(r'(\d)\s*([.,])\s*(\d{2})(?!\d)'), (m) => '${m[1]}${m[2]}${m[3]}')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}