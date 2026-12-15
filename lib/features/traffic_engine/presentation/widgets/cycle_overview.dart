import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../domain/entities/budget_cycle.dart';
import '../../domain/entities/commitment.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/entities/cycle_summary.dart';
import '../../domain/entities/user_profile.dart';
import '../providers/traffic_engine_provider.dart';
import 'commitment_icon.dart';

/// Pestaña "Presupuesto": perfil, fechas, cómo se reparte el presupuesto,
/// compromisos fijos apartados y plan de compensación.
class CycleOverview extends StatelessWidget {
  final VoidCallback onStartNew;

  /// Abre la edición del presupuesto activo (C8).
  final VoidCallback onEdit;
  final EdgeInsets padding;

  const CycleOverview({
    super.key,
    required this.onStartNew,
    required this.onEdit,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final engine = context.watch<TrafficEngineProvider>();
    final cycle = engine.cycle;
    final summary = engine.summary;
    if (cycle == null) return const SizedBox.shrink();

    return ListView(
      padding: padding,
      children: [
        FadeSlideIn(child: _HeaderCard(cycle: cycle, summary: summary)),
        const SizedBox(height: 16),
        FadeSlideIn(
          index: 1,
          child: _SplitCard(cycle: cycle, spent: summary?.totalSpent ?? 0),
        ),
        const SizedBox(height: 24),
        Text('Compromisos fijos', style: AppTextStyles.title),
        const SizedBox(height: 4),
        Text(
          'Apartados al empezar. No hace falta registrarlos como gasto.',
          style: AppTextStyles.label,
        ),
        const SizedBox(height: 10),
        if (engine.commitments.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'En este presupuesto no apartaste compromisos fijos.',
              style: AppTextStyles.label,
            ),
          )
        else
          for (final (i, c) in engine.commitments.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FadeSlideIn(
                key: ValueKey(c.id),
                index: i + 2,
                child: _CommitmentRow(
                  commitment: c,
                  days: cycle.totalDays,
                  start: cycle.startDate,
                ),
              ),
            ),
        const SizedBox(height: 16),
        Text('Si te pasas', style: AppTextStyles.title),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in CompensationMode.values)
              NeoChip(
                label: m.label,
                selected: cycle.mode == m,
                selectedColor: AppColors.savingsPurple,
                onTap: () => engine.changeMode(m),
              ),
          ],
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: NeoMotion.of(context, NeoMotion.medium),
          child: Text(
            cycle.mode.description,
            key: ValueKey(cycle.mode),
            style: AppTextStyles.label,
          ),
        ),
        const SizedBox(height: 24),
        if (!engine.cycleEnded) ...[
          SizedBox(
            width: double.infinity,
            child: NeoButton(
              label: 'Editar presupuesto',
              icon: Icons.edit_rounded,
              onPressed: onEdit,
            ),
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          width: double.infinity,
          child: NeoButton(
            label: 'Nuevo presupuesto',
            icon: Icons.autorenew_rounded,
            backgroundColor: AppColors.surfaceCard,
            onPressed: onStartNew,
          ),
        ),
      ],
    );
  }
}

IconData profileIcon(UserProfile? p) => switch (p) {
      UserProfile.student => Icons.school_rounded,
      UserProfile.professional => Icons.work_rounded,
      UserProfile.freelance => Icons.bolt_rounded,
      null => Icons.person_rounded,
    };

class _HeaderCard extends StatelessWidget {
  final BudgetCycle cycle;
  final CycleSummary? summary;

  const _HeaderCard({required this.cycle, required this.summary});

  @override
  Widget build(BuildContext context) {
    final profile = cycle.profile;
    final daysLeft = summary?.daysLeft;
    return NeoCard(
      backgroundColor: AppColors.statusGreenBg,
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surfaceCard,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.inkBorder, width: 2),
            ),
            child: Icon(profileIcon(profile), color: AppColors.inkBorder),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile == null ? 'Tu presupuesto' : 'Perfil ${profile.label}',
                  style: AppTextStyles.button,
                ),
                Text(
                  'Del ${DateFormatter.shortDate(cycle.startDate)} al '
                  '${DateFormatter.shortDate(cycle.endDate)} · ${cycle.totalDays} días',
                  style: AppTextStyles.label,
                ),
                if (daysLeft != null)
                  Text(
                    daysLeft == 1 ? 'Hoy es el último día' : 'Quedan $daysLeft días',
                    style: AppTextStyles.label,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Presupuesto → compromisos → lo que queda para gastar.
class _SplitCard extends StatelessWidget {
  final BudgetCycle cycle;
  final double spent;

  const _SplitCard({required this.cycle, required this.spent});

  @override
  Widget build(BuildContext context) {
    final reservedShare =
        cycle.budget > 0 ? (cycle.reserved / cycle.budget).clamp(0.0, 1.0) : 0.0;
    final spentShare =
        cycle.budget > 0 ? (spent / cycle.budget).clamp(0.0, 1.0 - reservedShare) : 0.0;

    return NeoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Line('Monto total', cycle.budget, style: AppTextStyles.button),
          if (cycle.reserved > 0)
            _Line('Compromisos fijos', -cycle.reserved, swatch: AppColors.savingsPurple),
          _Line('Gastado', -spent, swatch: AppColors.statusYellowAccent),
          const Divider(color: AppColors.inkBorder, thickness: 1.5, height: 20),
          _Line(
            'Te queda',
            cycle.budget - cycle.reserved - spent,
            style: AppTextStyles.button,
          ),
          const SizedBox(height: 12),
          _StackedBar(reserved: reservedShare, spent: spentShare),
          const SizedBox(height: 8),
          Text(
            'Cuota diaria planificada: ${MoneyFormatter.format(cycle.plannedDaily)}',
            style: AppTextStyles.label.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final double amount;
  final TextStyle? style;
  final Color? swatch;

  const _Line(this.label, this.amount, {this.style, this.swatch});

  @override
  Widget build(BuildContext context) {
    final text = style ?? AppTextStyles.body;
    final sign = amount < 0 ? '− ' : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          if (swatch != null) ...[
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: swatch,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.inkBorder, width: 1.5),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(label, style: text)),
          CountUpText(
            value: amount.abs(),
            format: (v) => '$sign${MoneyFormatter.format(v)}',
            style: text,
          ),
        ],
      ),
    );
  }
}

class _StackedBar extends StatelessWidget {
  final double reserved;
  final double spent;

  const _StackedBar({required this.reserved, required this.spent});

  @override
  Widget build(BuildContext context) {
    final duration = NeoMotion.of(context, NeoMotion.slow);
    return Container(
      height: 16,
      decoration: BoxDecoration(
        color: AppColors.statusGreenBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.inkBorder, width: 2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LayoutBuilder(
          builder: (context, c) => Row(
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: c.maxWidth * reserved,
                color: AppColors.savingsPurple,
              ),
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: c.maxWidth * spent,
                color: AppColors.statusYellowAccent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommitmentRow extends StatelessWidget {
  final Commitment commitment;
  final int days;
  final DateTime start;

  const _CommitmentRow({
    required this.commitment,
    required this.days,
    required this.start,
  });

  @override
  Widget build(BuildContext context) {
    final c = commitment;
    return NeoCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderRadius: 16,
      shadowOffset: 2,
      child: Row(
        children: [
          CommitmentIcon(iconKey: c.iconKey),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title, style: AppTextStyles.button),
                if (c.isRecurring)
                  Text(
                    '${c.frequencyLabel} · '
                    '${MoneyFormatter.format(c.amount)} × ${c.timesIn(days, start: start)}',
                    style: AppTextStyles.label,
                  ),
              ],
            ),
          ),
          Text(
            MoneyFormatter.format(c.totalFor(days, start: start)),
            style: AppTextStyles.button.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
