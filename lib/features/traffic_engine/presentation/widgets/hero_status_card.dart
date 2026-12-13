import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/cycle_summary.dart';
import 'mochi_mascot.dart';
import 'status_ui.dart';

/// Tarjeta principal: estado + "Disponible seguro hoy" + Mochi.
/// Debe verse sin hacer scroll ("claridad en 2 segundos").
class HeroStatusCard extends StatelessWidget {
  final CycleSummary summary;

  const HeroStatusCard({super.key, required this.summary});

  @override
  Widget build(BuildContext context) {
    final status = summary.status;
    final usage = summary.usageRatio.isFinite ? summary.usageRatio : 1.0;

    return NeoCard(
      backgroundColor: status.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StatusPill(label: 'Estado ${status.label}', color: status.accent),
                    const SizedBox(height: 14),
                    Text('Disponible seguro hoy', style: AppTextStyles.label),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        MoneyFormatter.format(summary.availableToday),
                        style: AppTextStyles.heroAmount,
                      ),
                    ),
                  ],
                ),
              ),
              MochiMascot(status: status, size: 84),
            ],
          ),
          const SizedBox(height: 12),
          _UsageBar(ratio: usage, color: status.accent),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Gastado hoy ${MoneyFormatter.format(summary.spentToday)} de '
                '${MoneyFormatter.format(summary.todayQuota)}',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.inkBorder,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                summary.daysLeft == 1 ? 'Último día' : '${summary.daysLeft} días',
                style: AppTextStyles.label.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          if (summary.overToday > 0) ...[
            const SizedBox(height: 8),
            Text(
              'Te pasaste ${MoneyFormatter.format(summary.overToday)} hoy'
              '${summary.baseSavings >= summary.overToday ? ' (lo cubre tu Ahorro Base)' : ''}.',
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.inkBorder, width: 2),
      ),
      child: Text(label, style: AppTextStyles.button.copyWith(fontSize: 13)),
    );
  }
}

/// Barra de progreso plana (sin degradados) de lo usado hoy.
class _UsageBar extends StatelessWidget {
  final double ratio;
  final Color color;

  const _UsageBar({required this.ratio, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 14,
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.inkBorder, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedFractionallySizedBox(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            widthFactor: ratio.clamp(0.0, 1.0),
            heightFactor: 1,
            child: ColoredBox(color: color),
          ),
        ),
      ),
    );
  }
}