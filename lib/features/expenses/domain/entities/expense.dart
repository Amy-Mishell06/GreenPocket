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
  });

  GeoPoint? get location => latitude != null && longitude != null
      ? GeoPoint(latitude!, longitude!)
      : null;
}