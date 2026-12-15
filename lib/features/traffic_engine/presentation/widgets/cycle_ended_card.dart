import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/cycle_summary.dart';
import '../../domain/entities/traffic_status.dart';
import 'mochi_mood.dart';
import 'mochi_peek.dart';
import 'status_ui.dart';

/// Reemplaza al Hero Card cuando ya pasó el último día del ciclo:
/// muestra el balance final e invita a empezar el siguiente.
/// Mochi se asoma y celebra con confeti si sobró dinero, o suspira y da
/// ánimo si se pasó (con cara preocupada, no alarmada: ya no hay nada que
/// compensar, solo empezar de nuevo).
class CycleEndedCard extends StatelessWidget {
  final CycleSummary summary;
  final VoidCallback onStartNew;

  const CycleEndedCard({
    super.key,
    required this.summary,
    required this.onStartNew,
  });

  @override
  Widget build(BuildContext context) {
    final left = summary.remainingBudget;
    final underBudget = left >= 0;
    final status = underBudget ? TrafficStatus.green : TrafficStatus.red;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(top: MochiPeek.overhang(_mochiWidth)),
          child: _card(status, left),
        ),
        Positioned(
          top: 0,
          right: 12,
          child: MochiPeek(
            status: status,
            width: _mochiWidth,
            greeting: underBudget
                ? MochiGreeting.celebrate
                : MochiGreeting.sigh,
            mood: underBudget ? MochiMood.happy : MochiMood.worried,
            semanticsLabel: underBudget
                ? '¡Cerraste tu presupuesto con dinero de sobra!'
                : 'Esta vez te pasaste. El próximo lo logramos.',
          ),
        ),
      ],
    );
  }

  static const double _mochiWidth = 150;

  Widget _card(TrafficStatus status, double left) {
    return NeoCard(
      backgroundColor: status.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tu presupuesto terminó', style: AppTextStyles.title),
          const SizedBox(height: 10),
          Text(
            left >= 0 ? 'Te sobró' : 'Te pasaste',
            style: AppTextStyles.label,
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              MoneyFormatter.format(left.abs()),
              style: AppTextStyles.heroAmount,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Gastaste ${MoneyFormatter.format(summary.totalSpent)} '
            'de ${MoneyFormatter.format(summary.budget)}.',
            style: AppTextStyles.body.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: NeoButton(
              label: 'Crear nuevo presupuesto',
              icon: Icons.play_arrow_rounded,
              backgroundColor: AppColors.surfaceCard,
              onPressed: onStartNew,
            ),
          ),
        ],
      ),
    );
  }
}
