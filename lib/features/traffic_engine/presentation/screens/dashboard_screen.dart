import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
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
import '../widgets/cycle_ended_card.dart';
import '../widgets/hero_status_card.dart';
import '../mochi/mochi_director.dart';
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
    if (_sheetOpen || context.read<TrafficEngineProvider>().cycleEnded) return;
    _sheetOpen = true;
    if (fromShake) HapticFeedback.mediumImpact();
    // El formulario se abre DESPUÉS de cerrar el simulador, para que nunca
    // haya dos hojas a la vez ni se libere _sheetOpen con una abierta.
    double? toRegister;
    await showWhatIfSheet(context, onRegister: (amount) => toRegister = amount);
    if (toRegister != null && mounted) {
      await showAddExpenseSheet(context, initialAmount: toRegister);
    }
    _sheetOpen = false;
  }

  Future<void> _openAddExpense() async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    await showAddExpenseSheet(context);
    _sheetOpen = false;
  }

  void _openCycleSetup() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => const CycleSetupScreen(),
    ));
  }

  void _deleteExpense(Expense expense) {
    final provider = context.read<ExpensesProvider>();
    provider.delete(expense.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        backgroundColor: AppColors.inkBorder,
        content: Text('Gasto eliminado: ${expense.description}'),
        action: SnackBarAction(
          label: 'Deshacer',
          textColor: AppColors.statusGreenBg,
          onPressed: () => provider.restore(expense.id),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final ended = context.select<TrafficEngineProvider, bool>((e) => e.cycleEnded);

    return Scaffold(
      appBar: AppBar(
        title: const Text('GreenPocket'),
        actions: [
          IconButton(
            tooltip: 'Nuevo ciclo',
            icon: const Icon(Icons.autorenew_rounded),
            onPressed: _openCycleSetup,
          ),
          const _AccountMenu(),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            Selector<TrafficEngineProvider, CycleSummary?>(
              selector: (_, e) => e.summary,
              builder: (_, summary, _) {
                if (summary == null) return const SizedBox.shrink();
                return ended
                    ? CycleEndedCard(summary: summary, onStartNew: _openCycleSetup)
                    : Selector<ExpensesProvider, Expense?>(
                        selector: (_, p) => p.lastSaved,
                        builder: (_, saved, _) => HeroStatusCard(
                          summary: summary,
                          lastExpense: saved == null
                              ? null
                              : ExpenseRegistered(saved.id, brokeMargin: saved.brokeMargin),
                        ),
                      );
              },
            ),
            if (!ended) ...[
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
            ],
            Selector<ExpensesProvider, LeakZone?>(
              selector: (_, p) => p.currentZone,
              builder: (_, zone, _) => zone == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: LeakZoneBanner(zone: zone),
                    ),
            ),
            if (!ended) ...[
              const SizedBox(height: 16),
              Selector<TrafficEngineProvider, (double, double)>(
                selector: (_, e) =>
                    (e.summary?.baseSavings ?? 0, e.summary?.deficit ?? 0),
                builder: (_, data, _) =>
                    BaseSavingsCard(baseSavings: data.$1, deficit: data.$2),
              ),
            ],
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
                return Column(
                  children: [
                    for (final e in expenses)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ExpenseTile(
                          expense: e,
                          onDelete: () => _deleteExpense(e),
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

/// Menú de cuenta: muestra el correo y permite cerrar sesión.
class _AccountMenu extends StatelessWidget {
  const _AccountMenu();

  Future<void> _confirmSignOut(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.backgroundCanvas,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.inkBorder, width: 2),
        ),
        title: Text('¿Cerrar sesión?', style: AppTextStyles.title),
        content: Text(
          'Tus ciclos y gastos se quedan guardados en este teléfono.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancelar', style: AppTextStyles.button),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Cerrar sesión',
                style: AppTextStyles.button.copyWith(color: AppColors.statusRedAccent)),
          ),
        ],
      ),
    );
    if (ok == true) await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final email = context.select<AuthProvider, String?>((a) => a.user?.email);

    return PopupMenuButton<void>(
      tooltip: 'Cuenta',
      icon: const Icon(Icons.account_circle_rounded),
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.inkBorder, width: 2),
      ),
      itemBuilder: (_) => [
        PopupMenuItem<void>(
          enabled: false,
          child: Text(email ?? 'Tu cuenta', style: AppTextStyles.label),
        ),
        PopupMenuItem<void>(
          onTap: () => _confirmSignOut(context),
          child: Row(
            children: [
              const Icon(Icons.logout_rounded, color: AppColors.inkBorder, size: 20),
              const SizedBox(width: 10),
              Text('Cerrar sesión', style: AppTextStyles.body),
            ],
          ),
        ),
      ],
    );
  }
}
