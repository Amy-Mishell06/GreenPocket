import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/cycle_summary.dart';
import '../../domain/entities/traffic_status.dart';
import '../mochi/mochi_director.dart';
import 'mochi_peek.dart';
import 'status_ui.dart';

/// Tarjeta principal: estado + "Disponible seguro hoy", con Mochi asomado encima.
/// Debe verse sin hacer scroll ("claridad en 2 segundos").
class HeroStatusCard extends StatelessWidget {
  final CycleSummary summary;

  /// Reacción de Mochi al último gasto registrado (moneda o sobresalto).
  final ExpenseRegistered? lastExpense;

  const HeroStatusCard({super.key, required this.summary, this.lastExpense});

  @override
  Widget build(BuildContext context) {
    final status = summary.status;
    final usage = summary.usageRatio.isFinite ? summary.usageRatio : 1.0;

    // Mochi se asoma por el borde superior derecho; la tarjeta baja lo justo
    // para que sus patitas queden apoyadas en el borde.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(top: MochiPeek.overhang(_mochiWidth)),
          child: _card(status, usage),
        ),
        Positioned(
          top: 0,
          right: 12,
          child: MochiPeek(status: status, width: _mochiWidth, lastExpense: lastExpense),
        ),
      ],
    );
  }

  static const double _mochiWidth = 150;

  /// Aclara si el exceso de hoy lo cubre el colchón (A6: si el sobrante se
  /// reparte, el colchón es lo que te sobró y no se sumó a hoy).
  String _coveredNote() {
    if (summary.cushion < summary.overToday) return '';
    return summary.carriedToday > 0
        ? ' (lo cubre lo que te sobró)'
        : ' (lo cubre tu Ahorro Base)';
  }

  Widget _card(TrafficStatus status, double usage) {
    return NeoCard(
      backgroundColor: status.background,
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
            child: CountUpText(
              value: summary.availableToday,
              format: MoneyFormatter.format,
              style: AppTextStyles.heroAmount,
            ),
          ),
          const SizedBox(height: 12),
          _UsageBar(ratio: usage, color: status.accent),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Gastado hoy ${MoneyFormatter.format(summary.spentToday)} de '
                  '${MoneyFormatter.format(summary.todayQuota)}',
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.inkBorder,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
              '${_coveredNote()}.',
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