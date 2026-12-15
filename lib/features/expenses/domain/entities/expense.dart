import '../../../../core/constants/expense_categories.dart';
import '../../../../core/utils/geo_utils.dart';

/// Cómo se registró el gasto.
enum ExpenseSource {
  manual,
  voice,
  ocr;

  static ExpenseSource fromKey(String key) => ExpenseSource.values
      .firstWhere((s) => s.name == key, orElse: () => ExpenseSource.manual);
}

/// Si el movimiento resta (gasto) o suma (ingreso) al dinero del ciclo (A5).
enum ExpenseKind {
  expense,
  income;

  static ExpenseKind fromKey(String key) => ExpenseKind.values
      .firstWhere((k) => k.name == key, orElse: () => ExpenseKind.expense);
}

/// Un movimiento del ciclo: casi siempre un gasto, o un ingreso (A5).
class Expense {
  final String id;
  final String cycleId;
  final double amount;
  final ExpenseCategory category;
  final String description;
  final ExpenseSource source;
  final DateTime spentAt;
  final double? latitude;
  final double? longitude;

  /// true si este gasto hizo que el día superara la cuota segura.
  final bool brokeMargin;

  /// Gasto o ingreso. Los movimientos anteriores a v4 son gastos.
  final ExpenseKind kind;

  const Expense({
    required this.id,
    required this.cycleId,
    required this.amount,
    required this.category,
    required this.description,
    required this.source,
    required this.spentAt,
    this.latitude,
    this.longitude,
    this.brokeMargin = false,
    this.kind = ExpenseKind.expense,
  });

  bool get isIncome => kind == ExpenseKind.income;

  GeoPoint? get location => latitude != null && longitude != null
      ? GeoPoint(latitude!, longitude!)
      : null;
}