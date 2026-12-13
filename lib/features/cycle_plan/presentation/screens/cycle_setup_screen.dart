import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../../traffic_engine/domain/entities/compensation_mode.dart';
import '../../../traffic_engine/presentation/providers/traffic_engine_provider.dart';

/// Configuración del presupuesto base del ciclo.
class CycleSetupScreen extends StatefulWidget {
  const CycleSetupScreen({super.key});

  @override
  State<CycleSetupScreen> createState() => _CycleSetupScreenState();
}

enum _Period {
  weekly('Semanal', 7),
  biweekly('Quincenal', 15),
  monthly('Mensual', 30),
  custom('Otra fecha', 0);

  const _Period(this.label, this.days);
  final String label;
  final int days;
}

class _CycleSetupScreenState extends State<CycleSetupScreen> {
  final _budgetCtrl = TextEditingController();
  _Period _period = _Period.biweekly;
  CompensationMode _mode = CompensationMode.soft;
  late DateTime _start;
  late DateTime _end;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _start = DateTime(now.year, now.month, now.day);
    _end = _endFor(_period);
  }

  @override
  void dispose() {
    _budgetCtrl.dispose();
    super.dispose();
  }

  DateTime _endFor(_Period p) =>
      DateTime(_start.year, _start.month, _start.day + p.days - 1);

  int get _days => _end.difference(_start).inDays + 1;

  double? get _budget =>
      double.tryParse(_budgetCtrl.text.trim().replaceAll(',', '.'));

  Future<void> _pickEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _end,
      firstDate: _start,
      lastDate: DateTime(_start.year + 1, _start.month, _start.day),
      helpText: 'Último día del ciclo',
    );
    if (picked != null) {
      setState(() {
        _period = _Period.custom;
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
    setState(() {
      _saving = true;
      _error = null;
    });

    final navigator = Navigator.of(context);
    await context.read<TrafficEngineProvider>().startCycle(
          budget: budget,
          start: _start,
          end: _end,
          mode: _mode,
        );
    // La primera vez la app cambia sola al Dashboard; si se abrió desde
    // el Dashboard (nuevo ciclo), se cierra esta pantalla.
    if (navigator.canPop()) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final budget = _budget;
    final daily = budget != null && budget > 0 ? budget / _days : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Tu ciclo')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text('¿Cuánto tienes para este ciclo?', style: AppTextStyles.title),
            const SizedBox(height: 4),
            Text('GreenPocket lo convierte en una cuota diaria segura.',
                style: AppTextStyles.label),
            const SizedBox(height: 16),
            NeoTextField(
              controller: _budgetCtrl,
              label: 'Presupuesto',
              prefixText: '\$ ',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: AppTextStyles.amount,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),
            Text('Duración', style: AppTextStyles.button),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _Period.values)
                  NeoChip(
                    label: p.label,
                    selected: _period == p,
                    onTap: p == _Period.custom
                        ? _pickEnd
                        : () => setState(() {
                              _period = p;
                              _end = _endFor(p);
                            }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Del ${DateFormatter.shortDate(_start)} al ${DateFormatter.shortDate(_end)} · $_days días',
              style: AppTextStyles.label,
            ),
            const SizedBox(height: 20),
            Text('Si te pasas, ¿cómo compensar?', style: AppTextStyles.button),
            const SizedBox(height: 8),
            for (final m in CompensationMode.values) ...[
              _ModeOption(
                mode: m,
                selected: _mode == m,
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
                    Text('Cuota diaria', style: AppTextStyles.body),
                    Text(MoneyFormatter.format(daily), style: AppTextStyles.amount),
                  ],
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: AppTextStyles.body.copyWith(color: AppColors.statusRedAccent)),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: NeoButton(
                label: _saving ? 'Guardando…' : 'Empezar ciclo',
                icon: Icons.play_arrow_rounded,
                onPressed: _saving ? null : _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeOption extends StatelessWidget {
  final CompensationMode mode;
  final bool selected;
  final VoidCallback onTap;

  const _ModeOption({required this.mode, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: NeoCard(
        backgroundColor: selected ? AppColors.savingsPurple : AppColors.surfaceCard,
        padding: const EdgeInsets.all(14),
        shadowOffset: selected ? 1 : 3,
        borderRadius: 16,
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: AppColors.inkBorder,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Modo ${mode.label}', style: AppTextStyles.button),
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