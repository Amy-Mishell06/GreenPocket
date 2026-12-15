import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/leftover_mode.dart';
import '../providers/traffic_engine_provider.dart';

/// Ahorro Base: lo que ahorraste en días anteriores (rollover visible).
///
/// Si el ciclo reparte el sobrante (A6), muestra cuánto suma hoy a la cuota.
class BaseSavingsCard extends StatelessWidget {
  final double baseSavings;
  final double deficit;

  const BaseSavingsCard({super.key, required this.baseSavings, required this.deficit});

  @override
  Widget build(BuildContext context) {
    final (leftover, carriedToday) = context
        .select<TrafficEngineProvider, (LeftoverMode, double)>(
          (e) => (e.leftover, e.summary?.carriedToday ?? 0),
        );

    final hasDeficit = deficit > 0.004;
    final spread = !hasDeficit && leftover == LeftoverMode.nextDays;

    final String title;
    final String subtitle;
    final IconData icon;
    if (hasDeficit) {
      title = 'Déficit acumulado';
      subtitle = 'Se descuenta de tus próximos días.';
      icon = Icons.trending_down_rounded;
    } else if (spread) {
      title = 'Sobrante repartido';
      subtitle = carriedToday > 0.004
          ? 'Hoy suma +${MoneyFormatter.format(carriedToday)} a tu cuota.'
          : 'Lo que no gastes subirá tu cuota de los próximos días.';
      icon = Icons.update_rounded;
    } else {
      title = 'Ahorro Base';
      subtitle = 'Amortigua excesos antes de llegar a Rojo.';
      icon = Icons.shield_rounded;
    }

    return NeoCard(
      backgroundColor: hasDeficit ? AppColors.surfaceCard : AppColors.savingsPurple,
      child: Row(
        children: [
          Icon(icon, color: AppColors.inkBorder, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.title.copyWith(fontSize: 18)),
                Text(subtitle, style: AppTextStyles.label),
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