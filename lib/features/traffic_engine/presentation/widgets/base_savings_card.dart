import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';

/// Ahorro Base: lo que ahorraste en días anteriores (rollover visible).
class BaseSavingsCard extends StatelessWidget {
  final double baseSavings;
  final double deficit;

  const BaseSavingsCard({super.key, required this.baseSavings, required this.deficit});

  @override
  Widget build(BuildContext context) {
    final hasDeficit = deficit > 0.004;
    return NeoCard(
      backgroundColor: hasDeficit ? AppColors.surfaceCard : AppColors.savingsPurple,
      child: Row(
        children: [
          Icon(
            hasDeficit ? Icons.trending_down_rounded : Icons.shield_rounded,
            color: AppColors.inkBorder,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(hasDeficit ? 'Déficit acumulado' : 'Ahorro Base',
                    style: AppTextStyles.title.copyWith(fontSize: 18)),
                Text(
                  hasDeficit
                      ? 'Se descuenta de tus próximos días.'
                      : 'Amortigua excesos antes de llegar a Rojo.',
                  style: AppTextStyles.label,
                ),
              ],
            ),
          ),
          Text(
            MoneyFormatter.format(hasDeficit ? deficit : baseSavings),
            style: AppTextStyles.amount,
          ),
        ],
      ),
    );
  }
}