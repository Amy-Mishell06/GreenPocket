import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/entities/compensation_plan.dart';

/// Muestra las 3 estrategias para recuperar lo gastado de más.
/// [selected] es el modo activo del ciclo; [onSelect] lo cambia.
class CompensationBanner extends StatelessWidget {
  final List<CompensationPlan> plans;
  final CompensationMode selected;
  final ValueChanged<CompensationMode>? onSelect;
  final String title;

  const CompensationBanner({
    super.key,
    required this.plans,
    required this.selected,
    this.onSelect,
    this.title = 'Plan de compensación',
  });

  @override
  Widget build(BuildContext context) {
    if (plans.isEmpty) return const SizedBox.shrink();

    return NeoCard(
      backgroundColor: AppColors.statusYellowBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.title.copyWith(fontSize: 18)),
          const SizedBox(height: 2),
          Text(
            'Para recuperar ${MoneyFormatter.format(plans.first.deficit)}:',
            style: AppTextStyles.label,
          ),
          const SizedBox(height: 12),
          for (final plan in plans) ...[
            _PlanRow(
              plan: plan,
              selected: plan.mode == selected,
              onTap: onSelect == null ? null : () => onSelect!(plan.mode),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  final CompensationPlan plan;
  final bool selected;
  final VoidCallback? onTap;

  const _PlanRow({required this.plan, required this.selected, this.onTap});

  @override
  Widget build(BuildContext context) {
    final days = plan.daysAffected == 1 ? '1 día' : '${plan.daysAffected} días';
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? AppColors.surfaceCard : AppColors.statusYellowBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.inkBorder,
              width: selected ? 2.4 : 1.4,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: AppColors.inkBorder,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Modo ${plan.mode.label}',
                      style: AppTextStyles.button,
                    ),
                    Text(plan.mode.description, style: AppTextStyles.label),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // A1: lo que queda para gastar cada día, en grande.
                  Text(
                    '${MoneyFormatter.format(plan.dailyAllowance)}/día',
                    style: AppTextStyles.amount.copyWith(fontSize: 15),
                  ),
                  Text('para gastar · $days', style: AppTextStyles.label),
                  Text(
                    '-${MoneyFormatter.format(plan.dailyCut)} de tu cuota',
                    style: AppTextStyles.label.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
