import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/expense_categories.dart';
import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../../expenses/presentation/widgets/category_icon.dart';
import '../../../traffic_engine/domain/entities/traffic_status.dart';
import '../../../traffic_engine/presentation/providers/traffic_engine_provider.dart';
import '../../../traffic_engine/presentation/widgets/mochi_mood.dart';
import '../../../traffic_engine/presentation/widgets/mochi_peek.dart';
import '../../domain/weekly_report.dart';
import '../providers/stats_provider.dart';
import '../../../zone_stats/presentation/zone_share_card.dart';

/// Pestaña "Reporte" (C11): el informe del detective Mochi, el gasto de
/// cada semana y el detalle por categoría de la semana elegida.
class WeeklyReportView extends StatefulWidget {
  final EdgeInsets padding;

  const WeeklyReportView({super.key, this.padding = EdgeInsets.zero});

  @override
  State<WeeklyReportView> createState() => _WeeklyReportViewState();
}

class _WeeklyReportViewState extends State<WeeklyReportView> {
  /// Semana elegida en el gráfico; null = la actual.
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final report = context.select<StatsProvider, WeeklyReport?>(
      (p) => p.report,
    );
    if (report == null) return const SizedBox.shrink();
    final selected = (_selected ?? report.weeks.length - 1).clamp(
      0,
      report.weeks.length - 1,
    );
    final week = report.weeks[selected];

    return ListView(
      padding: widget.padding,
      children: [
        FadeSlideIn(child: _DetectiveCard(report: report)),
        const SizedBox(height: 24),
        Text('Gasto por semana', style: AppTextStyles.title),
        const SizedBox(height: 4),
        Text(
          'Toca una barra para ver esa semana.',
          style: AppTextStyles.label,
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          index: 1,
          child: NeoCard(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
            child: _WeekBarChart(
              weeks: report.weeks,
              selected: selected,
              onSelect: (i) => setState(() => _selected = i),
            ),
          ),
        ),
        const SizedBox(height: 16),
        FadeSlideIn(
          index: 2,
          child: _WeekDetail(
            week: week,
            isCurrent: selected == report.weeks.length - 1,
          ),
        ),
        const SizedBox(height: 16),
        const FadeSlideIn(index: 3, child: ZoneShareCard()),
      ],
    );
  }
}

/// Mochi con lupa y las pistas que encontró en los gastos.
class _DetectiveCard extends StatelessWidget {
  final WeeklyReport report;

  const _DetectiveCard({required this.report});

  static const double _mochiWidth = 120;

  static const _weekdays = [
    '', 'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábados',
    'domingos',
  ];

  List<(IconData, String)> _clueLines() {
    final c = report.clues;
    final lines = <(IconData, String)>[];
    final top = c.topCategory;
    if (top != null) {
      lines.add((
        top.icon,
        'Esta semana, ${top.label} se llevó el '
            '${(c.topCategoryShare * 100).round()}% de tus gastos.',
      ));
    }
    final change = c.changeVsLastWeek;
    if (change != null && change.abs() >= 0.01) {
      lines.add(
        change < 0
            ? (
                Icons.trending_down_rounded,
                'Gastaste ${MoneyFormatter.format(-change)} menos que la '
                    'semana pasada. ¡Buena pista!',
              )
            : (
                Icons.trending_up_rounded,
                'Gastaste ${MoneyFormatter.format(change)} más que la '
                    'semana pasada.',
              ),
      );
    }
    final wd = c.busiestWeekday;
    if (wd != null) {
      lines.add((
        Icons.calendar_today_rounded,
        'Los ${_weekdays[wd]} suelen ser tus días más caros.',
      ));
    }
    final big = c.biggestExpense;
    if (big != null) {
      final what = big.description.trim().isEmpty
          ? big.category.label
          : big.description.trim();
      lines.add((
        Icons.receipt_long_rounded,
        'Tu gasto más grande: $what por ${MoneyFormatter.format(big.amount)} '
            'el ${DateFormatter.shortDate(big.spentAt)}.',
      ));
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final status = context.select<TrafficEngineProvider, TrafficStatus>(
      (e) => e.status,
    );
    final lines = report.hasData ? _clueLines() : const <(IconData, String)>[];

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(top: MochiPeek.overhang(_mochiWidth)),
          child: NeoCard(
            backgroundColor: AppColors.savingsPurple,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.search_rounded, color: AppColors.inkBorder),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Informe del detective Mochi',
                        style: AppTextStyles.button,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (lines.isEmpty)
                  Text(
                    'Todavía no hay pistas. Registra tus gastos y Mochi '
                    'investigará en qué se va tu dinero.',
                    style: AppTextStyles.body,
                  )
                else
                  for (final (icon, text) in lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(icon, size: 20, color: AppColors.inkBorder),
                          const SizedBox(width: 8),
                          Expanded(child: Text(text, style: AppTextStyles.body)),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 12,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              MochiPeek(
                status: status,
                width: _mochiWidth,
                mood: MochiMood.happy,
                semanticsLabel: 'Mochi investiga tus gastos con su lupa.',
              ),
              // La lupa del detective, junto a su patita.
              Positioned(
                left: -6,
                bottom: MochiPeek.overhang(_mochiWidth) * 0.05,
                child: const _MagnifierBadge(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MagnifierBadge extends StatelessWidget {
  const _MagnifierBadge();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Transform.rotate(
        angle: -0.3,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.inkBorder, width: 2),
          ),
          child: Icon(
            Icons.search_rounded,
            size: 22,
            color: AppColors.inkBorder,
          ),
        ),
      ),
    );
  }
}

/// Barras de gasto por semana (una sola serie, un solo eje). Solo la
/// semana elegida muestra su monto; las demás, al tocarlas.
class _WeekBarChart extends StatelessWidget {
  final List<WeekStat> weeks;
  final int selected;
  final ValueChanged<int> onSelect;

  const _WeekBarChart({
    required this.weeks,
    required this.selected,
    required this.onSelect,
  });

  static const double _plotHeight = 140;

  @override
  Widget build(BuildContext context) {
    final max = weeks.fold<double>(0, (m, w) => math.max(m, w.spent));
    final duration = NeoMotion.of(context, NeoMotion.medium);

    return Column(
      children: [
        SizedBox(
          height: _plotHeight + 24,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (i, w) in weeks.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selected,
                    label:
                        'Semana del ${DateFormatter.shortDate(w.start)}: '
                        '${MoneyFormatter.format(w.spent)}',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelect(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (i == selected)
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                MoneyFormatter.format(w.spent),
                                style: AppTextStyles.label.copyWith(
                                  color: AppColors.inkBorder,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: duration,
                            curve: Curves.easeOutCubic,
                            height: max == 0 || w.spent == 0
                                ? 0
                                : math.max(6, _plotHeight * w.spent / max),
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              color: i == selected
                                  ? AppColors.chartBar
                                  : AppColors.chartBarMuted,
                              border: Border.all(
                                color: AppColors.inkBorder,
                                width: 2,
                              ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Container(height: 2, color: AppColors.inkBorder),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final (i, w) in weeks.indexed)
              Expanded(
                child: Text(
                  i == weeks.length - 1
                      ? 'Esta'
                      : DateFormatter.shortDate(w.start),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: AppTextStyles.label.copyWith(
                    fontSize: 11,
                    color: i == selected ? AppColors.inkBorder : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Resumen de una semana: gastado, ingresos, lo que sobró y categorías.
class _WeekDetail extends StatelessWidget {
  final WeekStat week;
  final bool isCurrent;

  const _WeekDetail({required this.week, required this.isCurrent});

  @override
  Widget build(BuildContext context) {
    final saved = week.saved;
    final categories = week.categoriesSorted;
    final top = categories.isEmpty ? 0.0 : categories.first.value;

    return NeoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isCurrent
                ? 'Esta semana'
                : 'Semana del ${DateFormatter.shortDate(week.start)} '
                      'al ${DateFormatter.shortDate(week.end)}',
            style: AppTextStyles.button,
          ),
          const SizedBox(height: 10),
          _Row('Gastaste', week.spent),
          if (week.income > 0) _Row('Ingresos', week.income),
          if (saved != null)
            _Row(
              saved >= 0 ? 'Te sobró' : 'Te pasaste',
              saved.abs(),
              icon: saved >= 0
                  ? Icons.savings_rounded
                  : Icons.warning_amber_rounded,
            ),
          if (saved == null && week.count > 0)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'El ahorro se calcula solo para tu presupuesto actual.',
                style: AppTextStyles.label,
              ),
            ),
          const SizedBox(height: 14),
          Text('Por categoría', style: AppTextStyles.button),
          const SizedBox(height: 8),
          if (categories.isEmpty)
            Text('No registraste gastos esta semana.', style: AppTextStyles.label)
          else
            for (final entry in categories)
              _CategoryBar(
                category: entry.key,
                amount: entry.value,
                fraction: top == 0 ? 0 : entry.value / top,
              ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final double amount;
  final IconData? icon;

  const _Row(this.label, this.amount, {this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: AppColors.inkBorder),
            const SizedBox(width: 6),
          ],
          Expanded(child: Text(label, style: AppTextStyles.body)),
          Text(
            MoneyFormatter.format(amount),
            style: AppTextStyles.button.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra horizontal de una categoría, relativa a la que más gastó.
class _CategoryBar extends StatelessWidget {
  final ExpenseCategory category;
  final double amount;
  final double fraction;

  const _CategoryBar({
    required this.category,
    required this.amount,
    required this.fraction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(category.icon, size: 18, color: AppColors.inkBorder),
              const SizedBox(width: 6),
              Expanded(child: Text(category.label, style: AppTextStyles.body)),
              Text(
                MoneyFormatter.format(amount),
                style: AppTextStyles.body.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, c) => Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: NeoMotion.of(context, NeoMotion.medium),
                curve: Curves.easeOutCubic,
                width: math.max(8, c.maxWidth * fraction),
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.chartBar,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.inkBorder, width: 1.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
