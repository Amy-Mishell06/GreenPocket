/// Formateadores de moneda y fechas (USD, Ecuador).
class MoneyFormatter {
  MoneyFormatter._();

  /// 12.5 → "$12.50" · -3 → "-$3.00"
  static String format(double value) {
    final sign = value < 0 ? '-' : '';
    final abs = value.abs();
    final parts = abs.toStringAsFixed(2).split('.');
    final integer = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '$sign\$$integer.${parts[1]}';
  }

  /// Dólares → centavos (así se guardan en SQLite para evitar errores de redondeo).
  static int toCents(double value) => (value * 100).round();

  /// Centavos → dólares.
  static double fromCents(int cents) => cents / 100;
}

class DateFormatter {
  DateFormatter._();

  static const _months = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
  ];

  /// "13 dic"
  static String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  /// "Hoy, 13:20" · "Ayer, 09:05" · "11 dic, 18:40"
  static String relative(DateTime d, {DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());
    final day = _dateOnly(d);
    final time =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Hoy, $time';
    if (diff == 1) return 'Ayer, $time';
    return '${shortDate(d)}, $time';
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}