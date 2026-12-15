import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/expense.dart';
import 'category_icon.dart';

/// Fila de un movimiento (gasto o ingreso). Deslizar a la izquierda lo elimina.
class ExpenseTile extends StatelessWidget {
  final Expense expense;
  final VoidCallback onDelete;

  const ExpenseTile({super.key, required this.expense, required this.onDelete});

  IconData? get _sourceIcon => switch (expense.source) {
        ExpenseSource.voice => Icons.mic_rounded,
        ExpenseSource.ocr => Icons.receipt_long_rounded,
        ExpenseSource.manual => null,
      };

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey(expense.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.statusRedBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.inkBorder, width: 2),
        ),
        child: const Icon(Icons.delete_rounded, color: AppColors.inkBorder),
      ),
      child: NeoCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderRadius: 16,
        shadowOffset: 3,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: expense.isIncome
                    ? AppColors.statusGreenAccent
                    : expense.brokeMargin
                        ? AppColors.statusRedBg
                        : AppColors.statusGreenBg,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.inkBorder, width: 2),
              ),
              child: Icon(
                expense.isIncome ? Icons.savings_rounded : expense.category.icon,
                size: 20,
                color: AppColors.inkBorder,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expense.description,
                    style: AppTextStyles.body,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Text(DateFormatter.relative(expense.spentAt),
                          style: AppTextStyles.label),
                      if (_sourceIcon != null) ...[
                        const SizedBox(width: 6),
                        Icon(_sourceIcon, size: 14, color: AppColors.textMuted),
                      ],
                      if (expense.location != null) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.place_rounded, size: 14, color: AppColors.textMuted),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            // Ingreso con "+" (y círculo verde), gasto con "-" (A5).
            Text(
              '${expense.isIncome ? '+' : '-'}${MoneyFormatter.format(expense.amount)}',
              style: AppTextStyles.amount,
            ),
          ],
        ),
      ),
    );
  }
}