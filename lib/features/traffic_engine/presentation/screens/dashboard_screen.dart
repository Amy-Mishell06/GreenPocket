import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../cycle_plan/presentation/screens/cycle_setup_screen.dart';
import '../../../expenses/domain/entities/expense.dart';
import '../../../expenses/domain/entities/leak_zone.dart';
import '../../../expenses/presentation/providers/expenses_provider.dart';
import '../../../expenses/presentation/screens/add_expense_sheet.dart';
import '../../../expenses/presentation/widgets/expense_tile.dart';
import '../../../expenses/presentation/widgets/leak_zone_banner.dart';
import '../../data/datasources/shake_detector.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/entities/compensation_plan.dart';
import '../../domain/entities/cycle_summary.dart';
import '../providers/traffic_engine_provider.dart';
import '../widgets/compensation_banner.dart';
import '../widgets/base_savings_card.dart';
import '../widgets/hero_status_card.dart';
import 'what_if_sheet.dart';

/// Pantalla principal. Cada bloque usa su propio `Selector` para que,
/// por ejemplo, cambiar la lista de gastos no redibuje la tarjeta de Mochi.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  final _shake = ShakeDetector();
  StreamSubscription<void>? _shakeSub;
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shakeSub = _shake.onShake.listen((_) => _openWhatIf(fromShake: true));
    _shake.start();
    // Alerta preventiva de Zona de Fuga al abrir la app.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ExpensesProvider>().locate();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<TrafficEngineProvider>().refreshDay();
      _shake.start();
    } else if (state == AppLifecycleState.paused) {
      _shake.stop(); // no gastar batería en segundo plano
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shakeSub?.cancel();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _openWhatIf({bool fromShake = false}) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    if (fromShake) HapticFeedback.mediumImpact();
    await showWhatIfSheet(
      context,
      onRegister: (amount) => _openAddExpense(initialAmount: amount),
    );
    _sheetOpen = false;
  }

  Future<void> _openAddExpense({double? initialAmount}) async {
    if (_sheetOpen && initialAmount == null) return;
    _sheetOpen = true;
    await showAddExpenseSheet(context, initialAmount: initialAmount);
    _sheetOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('GreenPocket'),
        actions: [
          IconButton(
            tooltip: 'Nuevo ciclo',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const CycleSetupScreen(),
            )),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Selector<TrafficEngineProvider, CycleSummary?>(
              selector: (_, e) => e.summary,
              builder: (_, summary, _) => summary == null
                  ? const SizedBox.shrink()
                  : HeroStatusCard(summary: summary),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: NeoButton(
                    label: 'Registrar',
                    icon: Icons.add_rounded,
                    onPressed: _openAddExpense,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: NeoButton(
                    label: '¿Y si compro?',
                    icon: Icons.science_rounded,
                    backgroundColor: AppColors.surfaceCard,
                    onPressed: _openWhatIf,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Center(
              child: Text('Tip: agita el teléfono para abrir el simulador',
                  style: AppTextStyles.label),
            ),
            Selector<ExpensesProvider, LeakZone?>(
              selector: (_, p) => p.currentZone,
              builder: (_, zone, _) => zone == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: LeakZoneBanner(zone: zone),
                    ),
            ),
            const SizedBox(height: 16),
            Selector<TrafficEngineProvider, (double, double)>(
              selector: (_, e) =>
                  (e.summary?.baseSavings ?? 0, e.summary?.deficit ?? 0),
              builder: (_, data, _) =>
                  BaseSavingsCard(baseSavings: data.$1, deficit: data.$2),
            ),
            Selector<TrafficEngineProvider,
                (List<CompensationPlan>, CompensationMode?)>(
              selector: (_, e) => (e.plans, e.cycle?.mode),
              builder: (context, data, _) {
                final (plans, mode) = data;
                if (plans.isEmpty || mode == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: CompensationBanner(
                    plans: plans,
                    selected: mode,
                    onSelect: Provider.of<TrafficEngineProvider>(context, listen: false)
                        .changeMode,
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            Text('Movimientos', style: AppTextStyles.title),
            const SizedBox(height: 10),
            Selector<TrafficEngineProvider, List<Expense>>(
              selector: (_, e) => e.expenses,
              builder: (context, expenses, _) {
                if (expenses.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Aún no hay gastos en este ciclo. Toca "Registrar" o dicta uno.',
                      style: AppTextStyles.label,
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                final provider =
                    Provider.of<ExpensesProvider>(context, listen: false);
                return Column(
                  children: [
                    for (final e in expenses)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ExpenseTile(
                          expense: e,
                          onDelete: () => provider.delete(e.id),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}