import '../../expenses/domain/entities/expense.dart';

/// Total anónimo de una zona (~1 km), semana y categoría (A9.1). Es lo único
/// que sale del teléfono: sin cuenta, sin ubicación exacta y sin gastos
/// sueltos (ver docs/04_SUPABASE.md, sección 6).
class ZoneTotal {
  /// Centro de la zona: latitud y longitud redondeadas a 2 decimales.
  final double zoneLat;
  final double zoneLng;

  /// Lunes de la semana, sin hora.
  final DateTime weekStart;

  /// Clave de ExpenseCategory (food, transport…).
  final String category;
  final int amountCents;
  final int expenseCount;

  const ZoneTotal({
    required this.zoneLat,
    required this.zoneLng,
    required this.weekStart,
    required this.category,
    required this.amountCents,
    required this.expenseCount,
  });

  /// Formato que espera `submit_zone_totals` en Supabase.
  Map<String, Object> toJson() => {
    'zone_lat': zoneLat,
    'zone_lng': zoneLng,
    'week_start': _date(weekStart),
    'category': category,
    'amount_cents': amountCents,
    'expense_count': expenseCount,
  };

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}

/// Agrupa los gastos con ubicación por zona aproximada, semana y categoría.
/// Los ingresos y los gastos sin ubicación no se cuentan.
class BuildZoneTotals {
  const BuildZoneTotals();

  /// Semanas hacia atrás que acepta el servidor (no más de 8).
  static const int maxWeeks = 8;

  static DateTime weekStart(DateTime d) =>
      DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));

  /// Primer día que se envía: el lunes de hace [weeks] − 1 semanas, para no
  /// mandar semanas que el servidor descartaría.
  static DateTime firstDay(DateTime today, {int weeks = maxWeeks}) {
    final monday = weekStart(today);
    return DateTime(monday.year, monday.month, monday.day - 7 * (weeks - 1));
  }

  /// Redondea a 2 decimales (~1,1 km), igual que el servidor.
  static double roundZone(double v) => (v * 100).round() / 100;

  List<ZoneTotal> call(List<Expense> movements, {required DateTime today}) {
    final first = firstDay(today);
    final lastDay = DateTime(today.year, today.month, today.day);
    final groups = <String, _Group>{};

    for (final m in movements) {
      final lat = m.latitude;
      final lng = m.longitude;
      if (m.isIncome || lat == null || lng == null || m.amount <= 0) continue;
      final day = DateTime(m.spentAt.year, m.spentAt.month, m.spentAt.day);
      if (day.isBefore(first) || day.isAfter(lastDay)) continue;

      final zoneLat = roundZone(lat);
      final zoneLng = roundZone(lng);
      final week = weekStart(day);
      final key = '$zoneLat|$zoneLng|${week.millisecondsSinceEpoch}|${m.category.name}';
      final g = groups.putIfAbsent(
        key,
        () => _Group(zoneLat, zoneLng, week, m.category.name),
      );
      g.cents += (m.amount * 100).round();
      g.count++;
    }

    return [
      for (final g in groups.values)
        ZoneTotal(
          zoneLat: g.lat,
          zoneLng: g.lng,
          weekStart: g.week,
          category: g.category,
          amountCents: g.cents,
          expenseCount: g.count,
        ),
    ];
  }
}

class _Group {
  final double lat;
  final double lng;
  final DateTime week;
  final String category;
  int cents = 0;
  int count = 0;

  _Group(this.lat, this.lng, this.week, this.category);
}

/// Envía los totales al servidor. Devuelve cuántas filas se guardaron.
abstract class IZoneStatsSender {
  Future<int> submit(List<ZoneTotal> totals);
}
