import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/leftover_mode.dart';
import '../../domain/entities/savings_goal_progress.dart';
import '../providers/traffic_engine_provider.dart';

/// Ahorro Base: lo que ahorraste en días anteriores (rollover visible).
///
/// Si el ciclo reparte el sobrante (A6), muestra cuánto suma hoy a la cuota.
/// Si el ciclo tiene meta de ahorro (A7), muestra su avance debajo.
class BaseSavingsCard extends StatelessWidget {
  final double baseSavings;
  final double deficit;

  const BaseSavingsCard({super.key, required this.baseSavings, required this.deficit});

  @override
  Widget build(BuildContext context) {
    final (leftover, carriedToday, goal) = context
        .select<TrafficEngineProvider, (LeftoverMode, double, SavingsGoalProgress?)>(
          (e) => (e.leftover, e.summary?.carriedToday ?? 0, e.goalProgress),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
          if (goal != null) ...[
            const SizedBox(height: 14),
            _GoalSection(goal: goal),
          ],
        ],
      ),
    );
  }
}

/// Avance de la meta de ahorro (A7): lo apartado hasta hoy, cuánto se aparta
/// por día y si el gasto ya tocó la meta.
class _GoalSection extends StatelessWidget {
  final SavingsGoalProgress goal;

  const _GoalSection({required this.goal});

  @override
  Widget build(BuildContext context) {
    const tabular = [FontFeature.tabularFigures()];

    final String note;
    if (!goal.onTrack) {
      note = 'Ya usaste ${MoneyFormatter.format(goal.spentFromGoal)} de tu meta. '
          'Si sigues así ahorras ${MoneyFormatter.format(goal.projected)}.';
    } else if (goal.extra > 0.004) {
      note = 'Vas bien: con tu Ahorro Base llegarías a '
          '${MoneyFormatter.format(goal.projected)}.';
    } else {
      note = 'Vas bien: tu meta ya está apartada de tu cuota.';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.flag_rounded, color: AppColors.inkBorder, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Meta de ahorro · ${MoneyFormatter.format(goal.perDay)}/día',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '${MoneyFormatter.format(goal.setAsideSoFar)} de '
              '${MoneyFormatter.format(goal.goal)}',
              style: AppTextStyles.label.copyWith(
                color: AppColors.inkBorder,
                fontFeatures: tabular,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _GoalBar(
          ratio: goal.ratio,
          color: goal.onTrack
              ? AppColors.statusGreenAccent
              : AppColors.statusRedAccent,
        ),
        const SizedBox(height: 6),
        Text(note, style: AppTextStyles.label),
      ],
    );
  }
}

/// Barra plana del avance de la meta (mismo estilo que la del semáforo).
class _GoalBar extends StatelessWidget {
  final double ratio;
  final Color color;

  const _GoalBar({required this.ratio, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 12,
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