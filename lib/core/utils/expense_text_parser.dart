import '../constants/expense_categories.dart';

/// Resultado de interpretar una frase como "Gasté 4 dólares con 50 en almuerzo".
class ParsedExpense {
  final double? amount;

  /// Otra lectura posible del monto. El dictado escribe "dos cincuenta" como
  /// "250": se propone $2.50 en [amount] y $250 aquí, para que el usuario elija.
  final double? alternativeAmount;
  final ExpenseCategory category;
  final String description;

  const ParsedExpense({
    required this.amount,
    required this.category,
    required this.description,
    this.alternativeAmount,
  });

  bool get hasAmount => amount != null && amount! > 0;
}

/// Parser léxico local (ADR-003): extrae monto, categoría y descripción
/// de frases cortas dictadas o escritas, sin internet.
///
/// Ejemplos soportados:
/// - "Gasté 4 dólares con 50 en almuerzo" → 4.50, Comida
/// - "Café 2.75" / "café 2,75"            → 2.75, Comida
/// - "taxi 3 dólares"                       → 3.00, Transporte
/// - "copias cincuenta centavos"            → 0.50, Estudios
/// - "almuerzo tres con veinticinco"        → 3.25, Comida
/// - "pasaje dos cincuenta" / "2:50"        → 2.50 (jerga ecuatoriana)
class ExpenseTextParser {
  const ExpenseTextParser();

  static const _currencyWords = r'(?:dolares|dolar|usd|\$)';

  static final _conPattern = RegExp(
    r'(\d+)\s*' + _currencyWords + r'?\s*(?:con|y)\s*(\d{1,2})\b(?:\s*centavos?)?',
  );
  /// Jerga ecuatoriana: "dos cincuenta" = $2.50, "tres dólares veinticinco"
  /// = $3.25. Dos números seguidos, el segundo de 10 a 99, son dólares y
  /// centavos (nadie dice "dos cincuenta" para pagar $50).
  static final _slangPattern = RegExp(
    r'(?<![\d.,])\b(\d{1,3})\s+(?:' + _currencyWords + r'\s+)?([1-9]\d)\b(?![.,]\d)',
  );
  static final _centsOnlyPattern = RegExp(r'\b(\d{1,2})\s*centavos?\b');
  static final _currencyBefore = RegExp(r'\$\s*(\d+(?:[.,]\d{1,2})?)');
  static final _currencyAfter =
      RegExp(r'(\d+(?:[.,]\d{1,2})?)\s*(?:dolares|dolar|usd)\b');
  static final _decimalPattern = RegExp(r'\b(\d+)[.,](\d{1,2})\b');
  static final _integerPattern = RegExp(r'\b(\d+)\b');

  static const _fillerWords = {
    'gaste', 'pague', 'compre', 'gasto', 'un', 'una', 'en', 'de', 'del',
    'por', 'para', 'el', 'la', 'los', 'las', 'con', 'y', 'dolares', 'dolar',
    'usd', 'centavos', 'centavo', 'me', 'costo', 'hoy', 'fue',
  };

  /// Un número de 3 cifras escrito por el dictado, sin moneda ni decimales:
  /// "250" pudo ser "doscientos cincuenta" o "dos cincuenta" ($2.50).
  static final _ambiguousPattern = RegExp(
    r'(?<![\d.,$]\s?)\b([1-9]\d{2})\b(?![.,]\d)(?!\s*(?:dolares|dolar|usd|centavos?)\b)',
  );

  ParsedExpense parse(String input) {
    final normalized = _normalize(input);
    final text = _wordsToDigits(normalized);

    var amount = _extractAmount(text);
    double? alternative;
    // Solo si el número ya venía en cifras (dicho en palabras no es ambiguo)
    // y es el monto elegido. "300" no es ambiguo: nadie dice "tres cero cero".
    final ambiguous = _ambiguousPattern.firstMatch(normalized);
    if (ambiguous != null) {
      final n = int.parse(ambiguous.group(1)!);
      if (amount == n && n % 100 >= 10) {
        alternative = n.toDouble();
        amount = _round(n / 100);
      }
    }

    final category = _detectCategory(text);
    final description = _buildDescription(text, category);

    return ParsedExpense(
      amount: amount,
      alternativeAmount: alternative,
      category: category,
      description: description,
    );
  }

  // ---------------------------------------------------------------- monto

  double? _extractAmount(String text) {
    // 1) "4 dólares con 50" / "4 con 50" / "4 y 50 centavos"
    final con = _conPattern.firstMatch(text);
    if (con != null) {
      return _round(int.parse(con.group(1)!) + int.parse(con.group(2)!) / 100);
    }

    // 1b) "dos cincuenta" / "2 dólares 50" → 2.50 (antes que "50 dólares").
    final slang = _slangPattern.firstMatch(text);
    if (slang != null) {
      return _round(int.parse(slang.group(1)!) + int.parse(slang.group(2)!) / 100);
    }

    // 2) "$3.50" o "3.50 dólares"
    final withCurrency =
        _currencyBefore.firstMatch(text) ?? _currencyAfter.firstMatch(text);
    if (withCurrency != null) return _toDouble(withCurrency.group(1)!);

    // 3) "2.75" o "2,75"
    final decimal = _decimalPattern.firstMatch(text);
    if (decimal != null) {
      final cents = decimal.group(2)!.padRight(2, '0');
      return _round(int.parse(decimal.group(1)!) + int.parse(cents) / 100);
    }

    // 4) "50 centavos"
    final cents = _centsOnlyPattern.firstMatch(text);
    if (cents != null) return _round(int.parse(cents.group(1)!) / 100);

    // 5) último número entero ("almuerzo 4")
    final ints = _integerPattern.allMatches(text).toList();
    if (ints.isNotEmpty) return int.parse(ints.last.group(1)!).toDouble();

    return null;
  }

  double _toDouble(String raw) => _round(double.parse(raw.replaceAll(',', '.')));

  double _round(double v) => (v * 100).roundToDouble() / 100;

  // ------------------------------------------------------------ categoría

  ExpenseCategory _detectCategory(String text) {
    final tokens = text.split(RegExp(r'\s+'));
    for (final token in tokens) {
      final singular =
          token.length > 3 && token.endsWith('s') ? token.substring(0, token.length - 1) : token;
      for (final category in ExpenseCategory.values) {
        if (category.keywords.contains(token) ||
            category.keywords.contains(singular)) {
          return category;
        }
      }
    }
    return ExpenseCategory.other;
  }

  // ---------------------------------------------------------- descripción

  String _buildDescription(String text, ExpenseCategory category) {
    final words = text
        .replaceAll(RegExp(r'[\d.,$]+'), ' ')
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && !_fillerWords.contains(w))
        .toList();

    if (words.isEmpty) return category.label;
    final joined = words.join(' ');
    return joined[0].toUpperCase() + joined.substring(1);
  }

  // ------------------------------------------------------ normalización

  String _normalize(String input) {
    const accents = {
      'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n',
    };
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(accents[ch] ?? ch);
    }
    return buffer
        .toString()
        // El dictado a veces escribe "dos cincuenta" como hora: "2:50".
        .replaceAllMapped(RegExp(r'(\d):(\d{2})\b'), (m) => '${m[1]}.${m[2]}')
        .replaceAll(r'$', r' $ ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static const _units = {
    'cero': 0, 'uno': 1, 'dos': 2, 'tres': 3, 'cuatro': 4, 'cinco': 5,
    'seis': 6, 'siete': 7, 'ocho': 8, 'nueve': 9, 'diez': 10, 'once': 11,
    'doce': 12, 'trece': 13, 'catorce': 14, 'quince': 15, 'dieciseis': 16,
    'diecisiete': 17, 'dieciocho': 18, 'diecinueve': 19, 'veinte': 20,
    'veintiuno': 21, 'veintidos': 22, 'veintitres': 23, 'veinticuatro': 24,
    'veinticinco': 25, 'veintiseis': 26, 'veintisiete': 27, 'veintiocho': 28,
    'veintinueve': 29,
  };

  static const _hundreds = {
    'cien': 100, 'ciento': 100, 'doscientos': 200, 'doscientas': 200,
    'trescientos': 300, 'trescientas': 300, 'cuatrocientos': 400,
    'cuatrocientas': 400, 'quinientos': 500, 'quinientas': 500,
    'seiscientos': 600, 'seiscientas': 600, 'setecientos': 700,
    'setecientas': 700, 'ochocientos': 800, 'ochocientas': 800,
    'novecientos': 900, 'novecientas': 900,
  };

  static const _tens = {
    'treinta': 30, 'cuarenta': 40, 'cincuenta': 50, 'sesenta': 60,
    'setenta': 70, 'ochenta': 80, 'noventa': 90,
  };

  /// Convierte números dichos con palabras ("tres con veinticinco",
  /// "treinta y cinco", "ciento cincuenta") a dígitos para que las RegExp
  /// los encuentren. Una centena se une con lo que sigue (150), pero dos
  /// números sueltos quedan separados ("dos cincuenta" → "2 50").
  String _wordsToDigits(String text) {
    final tokens = text.split(' ');
    final out = <String>[];

    for (var i = 0; i < tokens.length; i++) {
      final t = tokens[i];
      final next = i + 1 < tokens.length ? tokens[i + 1] : '';

      // "un dólar" / "una" solo cuentan como número junto a la moneda.
      if ((t == 'un' || t == 'una') &&
          (next == 'dolar' || next == 'dolares')) {
        out.add('1');
        continue;
      }

      final hundred = _hundreds[t];
      if (hundred != null) {
        // "ciento cincuenta" / "doscientos treinta y cinco" / "cien"
        final rest = t == 'cien' ? null : _belowHundred(tokens, i + 1);
        out.add('${hundred + (rest?.value ?? 0)}');
        i += rest?.length ?? 0;
        continue;
      }

      final small = _belowHundred(tokens, i);
      if (small != null) {
        out.add('${small.value}');
        i += small.length - 1;
        continue;
      }
      out.add(t);
    }
    return out.join(' ');
  }

  /// Número de 0 a 99 dicho en palabras desde [start] ("cinco",
  /// "veinticinco", "treinta y cinco"); [length] = palabras que usa.
  ({int value, int length})? _belowHundred(List<String> tokens, int start) {
    if (start >= tokens.length) return null;
    final t = tokens[start];
    final unit = _units[t];
    if (unit != null) return (value: unit, length: 1);

    final tens = _tens[t];
    if (tens == null) return null;
    if (start + 2 < tokens.length && tokens[start + 1] == 'y') {
      final u = _units[tokens[start + 2]];
      if (u != null && u > 0 && u < 10) return (value: tens + u, length: 3);
    }
    return (value: tens, length: 1);
  }
}