import 'package:material_ui/material_ui.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../../traffic_engine/domain/entities/what_if_result.dart';
import '../../../traffic_engine/presentation/widgets/mochi_mascot.dart';
import '../../../traffic_engine/presentation/widgets/status_ui.dart';

/// Confirmación antes de guardar (ADR-003): muestra cómo queda el semáforo
/// y la reacción de Mochi para que el usuario corrija errores del OCR/voz.
class ImpactPreviewCard extends StatelessWidget {
  final WhatIfResult result;

  const ImpactPreviewCard({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final after = result.after;
    final plan = result.plans.isEmpty ? null : result.plans.first;

    return NeoCard(
      backgroundColor: after.status.background,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MochiMascot(status: after.status, size: 56, showPhrase: true),
          const SizedBox(height: 10),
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
              'Compensación sugerida: -${MoneyFormatter.format(plan.dailyCut)}/día '
              'por ${plan.daysAffected} días.',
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