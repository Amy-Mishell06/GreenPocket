import '../entities/expense.dart';
import '../entities/leak_zone.dart';
import '../repositories/i_expense_repository.dart';
import '../repositories/i_leak_zone_repository.dart';
import 'detect_leak_zone.dart';

/// Resultado de guardar un gasto: indica si tocó o creó una Zona de Fuga.
class AddExpenseResult {
  final LeakZone? zone;
  final bool zoneIsNew;

  const AddExpenseResult({this.zone, this.zoneIsNew = false});
}

/// Guarda el gasto y, si rompió el margen y tiene ubicación,
/// actualiza las Zonas de Fuga.
class AddExpense {
  final IExpenseRepository _expenses;
  final ILeakZoneRepository _zones;
  final DetectLeakZone _detect;

  const AddExpense(
    this._expenses,
    this._zones, {
    DetectLeakZone detect = const DetectLeakZone(),
  }) : _detect = detect;

  /// [since]: desde cuándo cuentan los gastos y las zonas (ver
  /// LeakZoneWindow). Sin él se usa todo el historial.
  Future<AddExpenseResult> call(Expense expense, {DateTime? since}) async {
    // Se leen ANTES de guardar para no contar el gasto nuevo dos veces.
    final location = expense.location;
    final shouldCheckZone = expense.brokeMargin && location != null;
    final previous = shouldCheckZone
        ? await _expenses.getMarginBreakersWithLocation(since: since)
        : const <Expense>[];

    await _expenses.addExpense(expense);

    if (!shouldCheckZone) return const AddExpenseResult();

    final decision = _detect(
      point: location,
      previousBreakers: previous.map((e) => e.location!).toList(),
      // Las zonas caducadas no cuentan: si el usuario vuelve a fallar ahí,
      // se crea una zona nueva con los gastos recientes.
      zones: [
        for (final zone in await _zones.getZones())
          if (since == null || zone.isActiveSince(since)) zone,
      ],
    );

    return switch (decision) {
      NoLeakZone() => const AddExpenseResult(),
      HitExistingZone(:final zone) =>
        AddExpenseResult(zone: await _zones.registerHit(zone)),
      CreateLeakZone(:final center, :final hits) => AddExpenseResult(
          zone: await _zones.createZone(center, hits),
          zoneIsNew: true,
        ),
    };
  }
}