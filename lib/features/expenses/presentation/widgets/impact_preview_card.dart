import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../../traffic_engine/domain/entities/compensation_plan.dart';
import '../../../traffic_engine/domain/entities/cycle_summary.dart';
import '../../../traffic_engine/domain/entities/what_if_result.dart';
import '../../../traffic_engine/presentation/widgets/mochi_mood.dart';
import '../../../traffic_engine/presentation/widgets/mochi_peek.dart';
import '../../../traffic_engine/presentation/widgets/status_ui.dart';

/// Confirmación antes de guardar (ADR-003): muestra cómo queda el semáforo
/// y la reacción de Mochi para que el usuario corrija errores del OCR/voz.
/// Mochi se asoma sobre la tarjeta y cambia de cara en vivo con el monto.
class ImpactPreviewCard extends StatelessWidget {
  final WhatIfResult result;

  const ImpactPreviewCard({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final after = result.after;
    final plan = result.plans.isEmpty ? null : result.plans.first;
    final mood = MochiMood.fromStatus(after.status);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(top: MochiPeek.overhang(_mochiWidth)),
          child: _card(after, plan, mood),
        ),
        Positioned(
          top: 0,
          left: 12,
          child: MochiPeek(status: after.status, width: _mochiWidth),
        ),
      ],
    );
  }

  static const double _mochiWidth = 110;

  Widget _card(CycleSummary after, CompensationPlan? plan, MochiMood mood) {
    return NeoCard(
      backgroundColor: after.status.background,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(mood.phrase, style: AppTextStyles.body),
          const SizedBox(height: 6),
          Text(
            result.statusChanged
                ? 'Tu semáforo pasa de ${result.before.status.label} a ${after.status.label}.'
                : 'Tu semáforo sigue en ${after.status.label}.',
            style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
          ),
          Text(
            'Disponible seguro hoy: ${MoneyFormatter.format(after.availableToday)}',
            style: AppTextStyles.label.copyWith(
              color: AppColors.inkBorder,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (plan != null)
            Text(
              'Compensación sugerida: podrás gastar '
              '${MoneyFormatter.format(plan.dailyAllowance)}/día por ${plan.daysAffected} días '
              '(-${MoneyFormatter.format(plan.dailyCut)}/día).',
              style: AppTextStyles.label.copyWith(
                color: AppColors.inkBorder,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}
