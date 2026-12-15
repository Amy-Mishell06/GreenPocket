import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../../traffic_engine/domain/entities/budget_cycle.dart';
import '../../../traffic_engine/domain/entities/commitment.dart';
import '../../../traffic_engine/domain/entities/compensation_mode.dart';
import '../../../traffic_engine/domain/entities/leftover_mode.dart';
import '../../../traffic_engine/domain/entities/traffic_status.dart';
import '../../../traffic_engine/domain/entities/user_profile.dart';
import '../../../traffic_engine/presentation/providers/traffic_engine_provider.dart';
import '../../../traffic_engine/presentation/widgets/commitment_icon.dart';
import '../../../traffic_engine/presentation/widgets/mochi_mood.dart';
import '../../../traffic_engine/presentation/widgets/mochi_peek.dart';

/// Configuración del presupuesto base del ciclo.
///
/// Primero se elige el perfil (Universitario, Profesional, Independiente),
/// que precarga la duración, los montos rápidos y el plan de compensación.
/// Todo se puede cambiar antes de empezar. El siguiente ciclo recuerda el
/// perfil del anterior.
///
/// Con [editing] cambia el presupuesto activo (C8): monto, fecha de fin,
/// compromisos y ajustes, sin perder los gastos ya registrados.
class CycleSetupScreen extends StatefulWidget {
  final bool editing;

  const CycleSetupScreen({super.key, this.editing = false});

  static Route<void> editRoute() => MaterialPageRoute<void>(
        builder: (_) => const CycleSetupScreen(editing: true),
      );

  @override
  State<CycleSetupScreen> createState() => _CycleSetupScreenState();
}

class _CycleSetupScreenState extends State<CycleSetupScreen> {
  final _budgetCtrl = TextEditingController();
  final _goalCtrl = TextEditingController();
  UserProfile? _profile;
  LeftoverMode _leftover = LeftoverMode.savings;

  /// Duración elegida entre las del perfil; null = fecha elegida a mano.
  int? _presetDays = 15;
  CompensationMode _mode = CompensationMode.soft;
  late DateTime _start;
  late DateTime _end;
  bool _saving = false;
  String? _error;

  /// Compromisos marcados: clave del sugerido → monto y frecuencia.
  final Map<String, _Pick> _commitments = {};

  /// Desde qué parte de lo reservado se avisa (docs/05_PERFILES.md).
  static const double _heavyShare = 0.40;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _start = DateTime(now.year, now.month, now.day);
    _end = _endAfter(_presetDays!);
    final engine = context.read<TrafficEngineProvider>();
    final current = engine.cycle;
    if (widget.editing && current != null) {
      _loadCycle(current, engine.commitments);
      return;
    }
    // Nuevo ciclo: se recuerda el perfil del anterior.
    final previous = current?.profile;
    if (previous != null) _applyProfile(previous);
  }

  /// C8: arranca con los valores del presupuesto activo.
  void _loadCycle(BudgetCycle cycle, List<Commitment> commitments) {
    final profile = cycle.profile ?? UserProfile.student;
    _profile = profile;
    _start = DateTime(
      cycle.startDate.year,
      cycle.startDate.month,
      cycle.startDate.day,
    );
    _end = DateTime(cycle.endDate.year, cycle.endDate.month, cycle.endDate.day);
    _presetDays = profile.cycleDays.contains(cycle.totalDays)
        ? cycle.totalDays
        : null;
    _mode = cycle.mode;
    _leftover = cycle.leftover;
    _budgetCtrl.text = _amountText(cycle.budget);
    if (cycle.savingsGoal > 0) _goalCtrl.text = _amountText(cycle.savingsGoal);
    for (final c in commitments) {
      final key = c.iconKey;
      if (key == null || CommitmentPreset.byKey(key) == null) continue;
      _commitments[key] = _Pick(c.amount, c.frequency, c.timesPerWeek);
    }
  }

  static String _amountText(double v) =>
      v.toStringAsFixed(v % 1 == 0 ? 0 : 2);
  void _applyProfile(UserProfile profile) {
    // Cada perfil sugiere otros pagos: se limpia la selección al cambiar.
    if (_profile != profile) _commitments.clear();
    _profile = profile;
    _presetDays = profile.defaultDays;
    _end = _endAfter(profile.defaultDays);
    _mode = profile.defaultMode;
  }

  void _setBudget(double amount) {
    _budgetCtrl.text = _amountText(amount);
    setState(() => _error = null);
  }

  static String _durationLabel(int days) => switch (days) {
    7 => 'Semanal',
    15 => 'Quincenal',
    30 => 'Mensual',
    _ => '$days días',
  };

  @override
  void dispose() {
    _budgetCtrl.dispose();
    _goalCtrl.dispose();
    super.dispose();
  }

  DateTime _endAfter(int days) =>
      DateTime(_start.year, _start.month, _start.day + days - 1);

  // En UTC para que un cambio de horario no reste un día.
  int get _days =>
      BudgetCycle.dateOnly(_end)
          .difference(BudgetCycle.dateOnly(_start))
          .inDays +
      1;

  double? get _budget =>
      double.tryParse(_budgetCtrl.text.trim().replaceAll(',', '.'));

  /// Meta de ahorro escrita (A7); 0 si está vacía.
  double get _goal =>
      double.tryParse(_goalCtrl.text.trim().replaceAll(',', '.')) ?? 0;

  /// Lo que se aparta al empezar: cada compromiso según su frecuencia (C9).
  double get _reserved {
    var total = 0.0;
    for (final pick in _commitments.values) {
      total += pick.total(_days, _start);
    }
    return total;
  }

  List<Commitment> _buildCommitments() {
    const uuid = Uuid();
    return [
      for (final entry in _commitments.entries)
        if (CommitmentPreset.byKey(entry.key) case final preset?)
          Commitment(
            id: uuid.v4(),
            title: preset.title,
            amount: entry.value.amount,
            frequency: entry.value.frequency,
            timesPerWeek: entry.value.timesPerWeek,
            iconKey: preset.key,
          ),
    ];
  }

  void _toggleCommitment(CommitmentPreset preset) {
    setState(() {
      if (_commitments.remove(preset.key) == null) {
        _commitments[preset.key] = _Pick(preset.amount, preset.frequency, 3);
      }
      _error = null;
    });
  }

  Future<void> _editCommitment(CommitmentPreset preset) async {
    final pick = await showDialog<_Pick>(
      context: context,
      builder: (_) => _CommitmentDialog(
        preset: preset,
        initial:
            _commitments[preset.key] ??
            _Pick(preset.amount, preset.frequency, 3),
        days: _days,
        start: _start,
      ),
    );
    if (pick != null && mounted) {
      setState(() => _commitments[preset.key] = pick);
    }
  }


  /// Al editar, el presupuesto no puede terminar antes de hoy.
  DateTime get _firstEnd {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return widget.editing && today.isAfter(_start) ? today : _start;
  }

  Future<void> _pickEnd() async {
    final first = _firstEnd;
    final picked = await showDatePicker(
      context: context,
      initialDate: _end.isBefore(first) ? first : _end,
      firstDate: first,
      lastDate: DateTime(_start.year + 1, _start.month, _start.day),
      helpText: 'Último día del presupuesto',
    );
    if (picked != null) {
      setState(() {
        _presetDays = null;
        _end = picked;
      });
    }
  }

  Future<void> _save() async {
    final budget = _budget;
    if (budget == null || budget <= 0) {
      setState(() => _error = 'Escribe un presupuesto mayor a 0.');
      return;
    }
    if (_reserved >= budget) {
      setState(
        () => _error =
            'Tus compromisos fijos (${MoneyFormatter.format(_reserved)}) '
            'no caben en el presupuesto. Quita alguno o sube el monto.',
      );
      return;
    }
    final goal = _goal;
    if (goal < 0 || (goal > 0 && _reserved + goal >= budget)) {
      setState(
        () => _error =
            'Tu meta de ahorro no cabe en lo que queda después de los '
            'compromisos. Prueba con una meta más baja.',
      );
      return;
    }
    if (widget.editing && _end.isBefore(_firstEnd)) {
      setState(() => _error = 'El presupuesto no puede terminar antes de hoy.');
      return;
    }
    final engine = context.read<TrafficEngineProvider>();
    // Reemplazar un ciclo que sigue en curso cierra el actual: se confirma.
    if (!widget.editing &&
        engine.hasCycle &&
        !engine.cycleEnded &&
        !await _confirmReplace()) {
      return;
    }
    if (!mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    final navigator = Navigator.of(context);
    try {
      if (widget.editing) {
        await engine.updateCycle(
          budget: budget,
          end: _end,
          mode: _mode,
          profile: _profile,
          commitments: _buildCommitments(),
          leftover: _leftover,
          savingsGoal: goal,
        );
      } else {
        await engine.startCycle(
          budget: budget,
          start: _start,
          end: _end,
          mode: _mode,
          profile: _profile,
          commitments: _buildCommitments(),
          leftover: _leftover,
          savingsGoal: goal,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar el presupuesto. Inténtalo de nuevo.';
        });
      }
      return;
    }
    // La primera vez la app cambia sola al Dashboard; si se abrió desde
    // el Dashboard (nuevo ciclo), se cierra esta pantalla.
    if (navigator.canPop()) navigator.pop();
  }

  Future<bool> _confirmReplace() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.backgroundCanvas,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.inkBorder, width: 2),
        ),
        title: Text('¿Cerrar el presupuesto actual?', style: AppTextStyles.title),
        content: Text(
          'Tu presupuesto actual todavía no termina. Si creas uno nuevo, '
          'el semáforo se reinicia y los gastos registrados se quedan en el presupuesto anterior.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancelar', style: AppTextStyles.button),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Empezar nuevo',
              style: AppTextStyles.button.copyWith(
                color: AppColors.statusRedAccent,
              ),
            ),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final budget = _budget;
    final reserved = _reserved;
    final goal = _goal > 0 ? _goal : 0.0;
    final spendable = budget == null ? null : budget - reserved - goal;
    final daily = budget != null && budget > 0 && spendable! > 0
        ? spendable / _days
        : null;
    final share = budget != null && budget > 0 ? reserved / budget : 0.0;
    final profile = _profile;
    final editing = widget.editing;

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Editar presupuesto' : 'Tu presupuesto'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            if (editing)
              Text(
                'Cambia el monto, la fecha de fin o tus compromisos. '
                'Los gastos que ya registraste se mantienen.',
                style: AppTextStyles.label,
              )
            else ...[
              Text('¿Cuál se parece más a ti?', style: AppTextStyles.title),
              const SizedBox(height: 4),
              Text(
                'Ajustamos la duración, los montos y el plan a tu forma de gastar.',
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 12),
              for (final (i, p) in UserProfile.values.indexed) ...[
                FadeSlideIn(
                  index: i,
                  child: _ProfileOption(
                    profile: p,
                    selected: _profile == p,
                    onTap: () => setState(() => _applyProfile(p)),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
            // El resto aparece al elegir un perfil, ya con sus valores sugeridos.
            if (profile != null) ...[
              // Primero cuánto dura y después cuánto hay: el monto se piensa
              // "para esos días".
              const SizedBox(height: 16),
              Text('¿Para cuántos días?', style: AppTextStyles.title),
              const SizedBox(height: 4),
              Text(
                'Hasta tu próximo pago: una semana, una quincena o un mes.',
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final days in profile.cycleDays)
                    NeoChip(
                      label: _durationLabel(days),
                      selected: _presetDays == days,
                      onTap: () => setState(() {
                        _presetDays = days;
                        _end = _endAfter(days);
                      }),
                    ),
                  NeoChip(
                    label: 'Otra fecha',
                    selected: _presetDays == null,
                    onTap: _pickEnd,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Del ${DateFormatter.shortDate(_start)} al ${DateFormatter.shortDate(_end)} · $_days días',
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 24),
              Text(
                '¿Cuánto tienes para esos días?',
                style: AppTextStyles.title,
              ),
              const SizedBox(height: 4),
              Text(
                'GreenPocket lo convierte en una cuota diaria segura.',
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 16),
              NeoTextField(
                controller: _budgetCtrl,
                label: 'Presupuesto',
                prefixText: '\$ ',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: AppTextStyles.amount,
                onChanged: (_) => setState(() {}),
              ),
              if (profile.suggestedBudgets.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final amount in profile.suggestedBudgets)
                      NeoChip(
                        label: MoneyFormatter.format(amount),
                        selected: budget == amount,
                        onTap: () => _setBudget(amount),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Text('Compromisos fijos', style: AppTextStyles.button),
              const SizedBox(height: 2),
              Text(
                'Lo que pagas sí o sí. Se aparta al empezar y no lo registras '
                'como gasto. Toca para marcar; mantén presionado para cambiar el monto.',
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 10),
              for (final (i, preset) in CommitmentPreset.forProfile(profile).indexed) ...[
                FadeSlideIn(
                  key: ValueKey('${profile.name}-${preset.key}'),
                  index: i,
                  child: _CommitmentOption(
                    preset: preset,
                    pick: _commitments[preset.key],
                    days: _days,
                    start: _start,
                    onTap: () => _toggleCommitment(preset),
                    onEdit: () => _editCommitment(preset),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (reserved > 0) ...[
                const SizedBox(height: 4),
                Text(
                  budget != null && budget > 0
                      ? 'Apartas ${MoneyFormatter.format(reserved)} · '
                          '${(share * 100).round()}% del presupuesto'
                      : 'Apartas ${MoneyFormatter.format(reserved)}',
                  style: AppTextStyles.body.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              if (share >= _heavyShare) ...[
                const SizedBox(height: 12),
                _HeavyCommitmentsWarning(
                  share: share,
                  softSelected: _mode == CompensationMode.soft,
                  onUseSoft: () => setState(() => _mode = CompensationMode.soft),
                ),
              ],
              const SizedBox(height: 12),
              const _UnplannedExpensesNote(),
              const SizedBox(height: 24),
              Text('Meta de ahorro', style: AppTextStyles.button),
              const SizedBox(height: 2),
              Text(
                'Opcional. Se aparta al empezar, como un compromiso fijo, '
                'y baja tu cuota diaria.',
                style: AppTextStyles.label,
              ),
              const SizedBox(height: 10),
              NeoTextField(
                controller: _goalCtrl,
                label: 'Quiero ahorrar',
                prefixText: '\$ ',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              if (goal > 0) ...[
                const SizedBox(height: 6),
                Text(
                  'Apartas ${MoneyFormatter.format(goal / _days)} por día '
                  'para llegar a tu meta.',
                  style: AppTextStyles.label,
                ),
              ],
              const SizedBox(height: 20),
              Text(
                '¿Qué hacemos con lo que te sobre cada día?',
                style: AppTextStyles.button,
              ),
              const SizedBox(height: 8),
              for (final l in LeftoverMode.values) ...[
                _ChoiceOption(
                  title: l.label,
                  description: l.description,
                  selected: _leftover == l,
                  onTap: () => setState(() => _leftover = l),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 12),
              Text(
                'Si te pasas, ¿cómo compensar?',
                style: AppTextStyles.button,
              ),
              const SizedBox(height: 8),
              for (final m in CompensationMode.values) ...[
                _ModeOption(
                  mode: m,
                  selected: _mode == m,
                  recommended: share >= _heavyShare
                      ? m == CompensationMode.soft
                      : m == profile.defaultMode,
                  onTap: () => setState(() => _mode = m),
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 12),
              if (daily != null)
                NeoCard(
                  backgroundColor: AppColors.statusGreenBg,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Cuota diaria', style: AppTextStyles.body),
                            if (reserved > 0 || goal > 0)
                              Text(
                                goal > 0
                                    ? 'Ya sin compromisos ni meta de ahorro'
                                    : 'Ya sin tus compromisos fijos',
                                style: AppTextStyles.label,
                              ),
                          ],
                        ),
                      ),
                      CountUpText(
                        value: daily,
                        format: MoneyFormatter.format,
                        style: AppTextStyles.amount,
                      ),
                    ],
                  ),
                ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.statusRedAccent,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: NeoButton(
                  label: _saving
                      ? 'Guardando…'
                      : editing
                      ? 'Guardar cambios'
                      : 'Crear presupuesto',
                  icon: editing
                      ? Icons.check_rounded
                      : Icons.play_arrow_rounded,
                  onPressed: _saving ? null : _save,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  final CompensationMode mode;
  final bool selected;
  final bool recommended;
  final VoidCallback onTap;

  const _ModeOption({
    required this.mode,
    required this.selected,
    required this.onTap,
    this.recommended = false,
  });

  @override
  Widget build(BuildContext context) {
    return NeoPressable(
      onTap: onTap,
      child: NeoCard(
        backgroundColor: selected
            ? AppColors.savingsPurple
            : AppColors.surfaceCard,
        padding: const EdgeInsets.all(14),
        shadowOffset: selected ? 1 : 3,
        borderRadius: 16,
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: AppColors.inkBorder,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Modo ${mode.label}',
                          style: AppTextStyles.button,
                        ),
                      ),
                      if (recommended) ...[
                        const SizedBox(width: 8),
                        const _Badge('Recomendado'),
                      ],
                    ],
                  ),
                  Text(mode.description, style: AppTextStyles.label),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Opción con radio, título y descripción (destino del sobrante, A6).
class _ChoiceOption extends StatelessWidget {
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  const _ChoiceOption({
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: NeoPressable(
        onTap: onTap,
        child: NeoCard(
          backgroundColor: selected
              ? AppColors.savingsPurple
              : AppColors.surfaceCard,
          padding: const EdgeInsets.all(14),
          shadowOffset: selected ? 1 : 3,
          borderRadius: 16,
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: AppColors.inkBorder,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.button),
                    Text(description, style: AppTextStyles.label),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Monto y frecuencia elegidos para un compromiso (C9).
class _Pick {
  final double amount;
  final CommitmentFrequency frequency;
  final int timesPerWeek;

  const _Pick(this.amount, this.frequency, this.timesPerWeek);

  int times(int days, DateTime start) => Commitment.occurrences(
    frequency,
    days,
    start: start,
    timesPerWeek: timesPerWeek,
  );

  double total(int days, DateTime start) => amount * times(days, start);

  String get label => Commitment.describe(frequency, timesPerWeek);
}

class _ProfileOption extends StatelessWidget {
  final UserProfile profile;
  final bool selected;
  final VoidCallback onTap;

  const _ProfileOption({
    required this.profile,
    required this.selected,
    required this.onTap,
  });

  static IconData _icon(UserProfile p) => switch (p) {
    UserProfile.student => Icons.school_rounded,
    UserProfile.professional => Icons.work_rounded,
    UserProfile.freelance => Icons.bolt_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: NeoPressable(
        onTap: onTap,
        child: NeoCard(
          backgroundColor: selected
              ? AppColors.statusGreenBg
              : AppColors.surfaceCard,
          padding: const EdgeInsets.all(14),
          shadowOffset: selected ? 1 : 3,
          borderRadius: 16,
          child: Row(
            children: [
              Icon(_icon(profile), color: AppColors.inkBorder, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(profile.label, style: AppTextStyles.button),
                    Text(profile.subtitle, style: AppTextStyles.label),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: AppColors.inkBorder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  const _Badge(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.statusGreenBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.inkBorder, width: 1.5),
      ),
      child: Text(text, style: AppTextStyles.label.copyWith(fontSize: 11)),
    );
  }
}

/// Un pago fijo sugerido: logo, nombre, monto, frecuencia y si está marcado.
class _CommitmentOption extends StatelessWidget {
  final CommitmentPreset preset;

  /// Monto y frecuencia elegidos; null = no marcado.
  final _Pick? pick;
  final int days;
  final DateTime start;
  final VoidCallback onTap;
  final VoidCallback onEdit;

  const _CommitmentOption({
    required this.preset,
    required this.pick,
    required this.days,
    required this.start,
    required this.onTap,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final selected = pick != null;
    final value = pick ?? _Pick(preset.amount, preset.frequency, 3);
    final once = value.frequency == CommitmentFrequency.once;
    final price = once
        ? MoneyFormatter.format(value.amount)
        : '${MoneyFormatter.format(value.amount)} · ${value.label}';
    final times = value.times(days, start);

    return Semantics(
      button: true,
      selected: selected,
      label: '${preset.title}, $price',
      onLongPressHint: 'cambiar el monto y la frecuencia',
      excludeSemantics: true,
      child: NeoPressable(
        onTap: onTap,
        onLongPress: onEdit,
        child: NeoCard(
          backgroundColor: selected
              ? AppColors.statusGreenBg
              : AppColors.surfaceCard,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shadowOffset: selected ? 1 : 3,
          borderRadius: 16,
          child: Row(
            children: [
              CommitmentIcon(iconKey: preset.key),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(preset.title, style: AppTextStyles.button),
                    Text(
                      !once && selected
                          ? '$price · ${MoneyFormatter.format(value.total(days, start))} '
                                '($times ${times == 1 ? 'vez' : 'veces'})'
                          : price,
                      style: AppTextStyles.label.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                IconButton(
                  onPressed: onEdit,
                  tooltip: 'Cambiar monto y frecuencia',
                  icon: const Icon(Icons.edit_rounded, size: 20),
                  color: AppColors.inkBorder,
                  visualDensity: VisualDensity.compact,
                ),
              AnimatedSwitcher(
                duration: NeoMotion.of(context, NeoMotion.medium),
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.add_circle_outline_rounded,
                  key: ValueKey(selected),
                  color: AppColors.inkBorder,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Recordatorio al cerrar los compromisos fijos: lo que no está en la lista
/// no se aparta, así que hay que registrarlo como gasto cuando ocurra.
class _UnplannedExpensesNote extends StatelessWidget {
  const _UnplannedExpensesNote();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.edit_note_rounded, size: 20, color: AppColors.inkBorder),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Si gastas en algo que no está en esta lista, aunque se repita '
            '(un pasaje extra, una salida), regístralo como gasto ese día.',
            style: AppTextStyles.label,
          ),
        ),
      ],
    );
  }
}

/// Aviso cuando los compromisos se llevan gran parte del presupuesto.
class _HeavyCommitmentsWarning extends StatelessWidget {
  final double share;
  final bool softSelected;
  final VoidCallback onUseSoft;

  const _HeavyCommitmentsWarning({
    required this.share,
    required this.softSelected,
    required this.onUseSoft,
  });

  static const double _mochiWidth = 120;

  @override
  Widget build(BuildContext context) {
    final percent = (share * 100).round();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(top: MochiPeek.overhang(_mochiWidth)),
          child: NeoCard(
            backgroundColor: AppColors.statusYellowBg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tus compromisos se llevan el $percent%',
                  style: AppTextStyles.button,
                ),
                const SizedBox(height: 4),
                Text(
                  'Queda poco margen para el día a día. Con el Modo Suave, '
                  'si te pasas, el ajuste se reparte en todos los días que quedan.',
                  style: AppTextStyles.body,
                ),
                if (!softSelected) ...[
                  const SizedBox(height: 10),
                  NeoChip(
                    label: 'Usar Modo Suave',
                    icon: Icons.spa_rounded,
                    selected: false,
                    onTap: onUseSoft,
                  ),
                ],
              ],
            ),
          ),
        ),
        const Positioned(
          top: 0,
          right: 12,
          child: MochiPeek(
            status: TrafficStatus.yellow,
            width: _mochiWidth,
            greeting: MochiGreeting.sigh,
            mood: MochiMood.worried,
            semanticsLabel: 'Mochi está preocupado por tus compromisos.',
          ),
        ),
      ],
    );
  }
}

/// Cambia el monto y la frecuencia de un compromiso (C9). Es dueño de su
/// controlador para que este viva hasta que termine la animación de cierre.
class _CommitmentDialog extends StatefulWidget {
  final CommitmentPreset preset;
  final _Pick initial;
  final int days;
  final DateTime start;

  const _CommitmentDialog({
    required this.preset,
    required this.initial,
    required this.days,
    required this.start,
  });

  @override
  State<_CommitmentDialog> createState() => _CommitmentDialogState();
}

class _CommitmentDialogState extends State<_CommitmentDialog> {
  late final _ctrl = TextEditingController(
    text: widget.initial.amount.toStringAsFixed(2),
  );
  late CommitmentFrequency _frequency = widget.initial.frequency;
  late int _timesPerWeek = widget.initial.timesPerWeek;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double? get _amount =>
      double.tryParse(_ctrl.text.trim().replaceAll(',', '.'));

  void _submit() {
    final v = _amount;
    if (v != null && v > 0) {
      Navigator.of(context).pop(_Pick(v, _frequency, _timesPerWeek));
    }
  }

  @override
  Widget build(BuildContext context) {
    final preset = widget.preset;
    final once = _frequency == CommitmentFrequency.once;
    final pick = _Pick(_amount ?? 0, _frequency, _timesPerWeek);
    final times = pick.times(widget.days, widget.start);
    return AlertDialog(
      backgroundColor: AppColors.backgroundCanvas,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.inkBorder, width: 2),
      ),
      title: Row(
        children: [
          CommitmentIcon(iconKey: preset.key, size: 32),
          const SizedBox(width: 10),
          Expanded(child: Text(preset.title, style: AppTextStyles.title)),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('¿Cada cuánto lo pagas?', style: AppTextStyles.button),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in CommitmentFrequency.values)
                  NeoChip(
                    label: f.label,
                    selected: _frequency == f,
                    onTap: () => setState(() => _frequency = f),
                  ),
              ],
            ),
            if (_frequency == CommitmentFrequency.perWeek) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Menos días',
                    onPressed: _timesPerWeek > 1
                        ? () => setState(() => _timesPerWeek--)
                        : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                  Expanded(
                    child: Text(
                      Commitment.describe(_frequency, _timesPerWeek),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Más días',
                    onPressed: _timesPerWeek < 6
                        ? () => setState(() => _timesPerWeek++)
                        : null,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            NeoTextField(
              controller: _ctrl,
              label: once ? 'Monto total' : 'Monto cada vez',
              prefixText: '\$ ',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
            if (!once && (_amount ?? 0) > 0) ...[
              const SizedBox(height: 8),
              Text(
                '$times ${times == 1 ? 'vez' : 'veces'} en ${widget.days} días · '
                'apartas ${MoneyFormatter.format(pick.total(widget.days, widget.start))}',
                style: AppTextStyles.label,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancelar', style: AppTextStyles.button),
        ),
        TextButton(
          onPressed: _submit,
          child: Text('Guardar', style: AppTextStyles.button),
        ),
      ],
    );
  }
}
