import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/expense_categories.dart';

extension ExpenseCategoryIcon on ExpenseCategory {
  IconData get icon => switch (this) {
        ExpenseCategory.food => Icons.restaurant_rounded,
        ExpenseCategory.transport => Icons.directions_bus_rounded,
        ExpenseCategory.leisure => Icons.celebration_rounded,
        ExpenseCategory.study => Icons.menu_book_rounded,
        ExpenseCategory.health => Icons.local_pharmacy_rounded,
        ExpenseCategory.other => Icons.category_rounded,
      };
}