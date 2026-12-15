import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../core/design_system/design_system.dart';
import '../../../../core/network/sync_worker.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../core/utils/money_formatter.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../cycle_plan/presentation/screens/cycle_setup_screen.dart';
import '../../../expenses/domain/entities/expense.dart';
import '../../../expenses/domain/entities/leak_zone.dart';
import '../../../expenses/presentation/providers/expenses_provider.dart';
import '../../../expenses/presentation/screens/add_expense_sheet.dart';
import '../../../expenses/presentation/widgets/expense_tile.dart';
import '../../../expenses/presentation/widgets/leak_zone_banner.dart';
import '../../../stats/presentation/widgets/weekly_report_view.dart';
import '../../../zone_stats/presentation/zone_share_provider.dart';
import '../../data/datasources/shake_detector.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/entities/compensation_plan.dart';
import '../../domain/entities/cycle_summary.dart';
import '../providers/traffic_engine_provider.dart';
import '../widgets/compensation_banner.dart';
import '../widgets/cycle_overview.dart';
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
      if (!mounted) return;
      context.read<ExpensesProvider>().locate();
      context.read<ZoneShareProvider>().syncIfDue();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<TrafficEngineProvider>().refreshDay();
      context.read<SyncWorker>().sync();
      context.read<ZoneShareProvider>().syncIfDue();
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
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CycleSetupScreen()));
  }

  void _deleteExpense(Expense expense) {
    final provider = context.read<ExpensesProvider>();
    provider.delete(expense.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.inkBorder,
          // Flotante y por encima de la barra de pestañas.
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          content: Text('Gasto eliminado: ${expense.description}'),
          action: SnackBarAction(
            label: 'Deshacer',
            textColor: AppColors.statusGreenBg,
            onPressed: () => provider.restore(expense.id),
          ),
        ),
      );
  }

  int _tab = 0;

  static const _tabs = [
    NeoPillTab(
      icon: Icons.wb_sunny_outlined,
      selectedIcon: Icons.wb_sunny_rounded,
      label: 'Hoy',
    ),
    NeoPillTab(
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
      label: 'Movimientos',
    ),
    NeoPillTab(
      icon: Icons.donut_large_outlined,
      selectedIcon: Icons.donut_large_rounded,
      label: 'Presupuesto',
    ),
    NeoPillTab(
      icon: Icons.insights_outlined,
      selectedIcon: Icons.insights_rounded,
      label: 'Reporte',
    ),
  ];

  /// Espacio al final de cada pestaña para que la barra flotante no tape nada.
  static const _pagePadding = EdgeInsets.fromLTRB(20, 4, 20, 112);

  @override
  Widget build(BuildContext context) {
    final ended = context.select<TrafficEngineProvider, bool>(
      (e) => e.cycleEnded,
    );
    final pages = [
      _todayTab(ended),
      _movementsTab(ended),
      CycleOverview(
        onStartNew: _openCycleSetup,
        onEdit: () => Navigator.of(context).push(CycleSetupScreen.editRoute()),
        padding: _pagePadding,
      ),
      const WeeklyReportView(padding: _pagePadding),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('GreenPocket'),
        actions: const [_ThemeMenu(), _AccountMenu()],
      ),
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            // IndexedStack conserva el estado de cada pestaña (Mochi incluido).
            IndexedStack(
              index: _tab,
              children: [
                for (final (i, page) in pages.indexed)
                  _TabPage(active: i == _tab, child: page),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Center(
                  child: NeoPillTabBar(
                    tabs: _tabs,
                    selectedIndex: _tab,
                    onSelected: (i) => setState(() => _tab = i),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _todayTab(bool ended) {
    return ListView(
      padding: _pagePadding,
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
                          : ExpenseRegistered(
                              saved.id,
                              brokeMargin: saved.brokeMargin,
                            ),
                    ),
                  );
          },
        ),
        if (!ended) ...[
          const SizedBox(height: 16),
          FadeSlideIn(
            index: 1,
            child: Row(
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
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Tip: agita el teléfono para abrir el simulador',
              style: AppTextStyles.label,
            ),
          ),
        ],
        Selector<ExpensesProvider, LeakZone?>(
          selector: (_, p) => p.currentZone,
          builder: (_, zone, _) => AnimatedSize(
            duration: NeoMotion.of(context, NeoMotion.medium),
            curve: Curves.easeOutCubic,
            child: zone == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: FadeSlideIn(child: LeakZoneBanner(zone: zone)),
                  ),
          ),
        ),
        if (!ended) ...[
          const SizedBox(height: 16),
          FadeSlideIn(
            index: 2,
            child: Selector<TrafficEngineProvider, (double, double)>(
              selector: (_, e) =>
                  (e.summary?.baseSavings ?? 0, e.summary?.deficit ?? 0),
              builder: (_, data, _) =>
                  BaseSavingsCard(baseSavings: data.$1, deficit: data.$2),
            ),
          ),
        ],
        Selector<
          TrafficEngineProvider,
          (List<CompensationPlan>, CompensationMode?)
        >(
          selector: (_, e) => (e.plans, e.cycle?.mode),
          builder: (context, data, _) {
            final (plans, mode) = data;
            if (plans.isEmpty || mode == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: FadeSlideIn(
                child: CompensationBanner(
                  plans: plans,
                  selected: mode,
                  onSelect: Provider.of<TrafficEngineProvider>(
                    context,
                    listen: false,
                  ).changeMode,
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _movementsTab(bool ended) {
    return Selector<TrafficEngineProvider, List<Expense>>(
      selector: (_, e) => e.expenses,
      builder: (context, expenses, _) {
        final total = expenses
            .where((e) => !e.isIncome)
            .fold<double>(0, (sum, e) => sum + e.amount);
        return ListView(
          padding: _pagePadding,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text('Movimientos', style: AppTextStyles.title),
                ),
                if (expenses.isNotEmpty)
                  CountUpText(
                    value: total,
                    format: MoneyFormatter.format,
                    style: AppTextStyles.button,
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              expenses.isEmpty
                  ? 'Aún no hay gastos en este presupuesto.'
                  : '${expenses.length} ${expenses.length == 1 ? 'gasto' : 'gastos'} '
                      'en este presupuesto · desliza uno para borrarlo',
              style: AppTextStyles.label,
            ),
            const SizedBox(height: 12),
            if (expenses.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Icon(
                      Icons.receipt_long_rounded,
                      size: 48,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Toca "Registrar" o dicta uno.',
                      style: AppTextStyles.label,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            for (final (i, e) in expenses.indexed)
              Padding(
                key: ValueKey(e.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: FadeSlideIn(
                  index: i,
                  child: ExpenseTile(
                    expense: e,
                    onDelete: () => _deleteExpense(e),
                  ),
                ),
              ),
            if (!ended) ...[
              const SizedBox(height: 4),
              NeoButton(
                label: 'Registrar',
                icon: Icons.add_rounded,
                onPressed: _openAddExpense,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Pestaña del IndexedStack: aparece con un fundido y un leve deslizamiento,
/// y pausa sus animaciones (Lottie) mientras no se ve.
class _TabPage extends StatelessWidget {
  final bool active;
  final Widget child;

  const _TabPage({required this.active, required this.child});

  @override
  Widget build(BuildContext context) {
    final duration = NeoMotion.of(context, NeoMotion.medium);
    return TickerMode(
      enabled: active,
      child: AnimatedOpacity(
        opacity: active ? 1 : 0,
        duration: duration,
        curve: Curves.easeOut,
        child: AnimatedSlide(
          offset: active ? Offset.zero : const Offset(0, 0.03),
          duration: duration,
          curve: Curves.easeOutCubic,
          child: child,
        ),
      ),
    );
  }
}

/// Cuenta: sin sesión, botón "Iniciar sesión"; con sesión, menú con el
/// correo y "Cerrar sesión".
/// Elegir tema claro, oscuro o según el teléfono (C12).
class _ThemeMenu extends StatelessWidget {
  const _ThemeMenu();

  static IconData _icon(AppThemeChoice c) => switch (c) {
    AppThemeChoice.system => Icons.brightness_auto_rounded,
    AppThemeChoice.light => Icons.light_mode_rounded,
    AppThemeChoice.dark => Icons.dark_mode_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>();
    return PopupMenuButton<AppThemeChoice>(
      tooltip: 'Tema: ${theme.choice.label}',
      icon: Icon(_icon(theme.choice)),
      initialValue: theme.choice,
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.inkBorder, width: 2),
      ),
      onSelected: theme.choose,
      itemBuilder: (_) => [
        for (final c in AppThemeChoice.values)
          PopupMenuItem<AppThemeChoice>(
            value: c,
            child: Row(
              children: [
                Icon(_icon(c), color: AppColors.inkBorder, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(c.label, style: AppTextStyles.body)),
                if (c == theme.choice)
                  Icon(Icons.check_rounded, color: AppColors.inkBorder, size: 20),
              ],
            ),
          ),
      ],
    );
  }
}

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
          side: BorderSide(color: AppColors.inkBorder, width: 2),
        ),
        title: Text('¿Cerrar sesión?', style: AppTextStyles.title),
        content: Text(
          'Tus presupuestos y gastos se quedan guardados en este teléfono.',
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
              'Cerrar sesión',
              style: AppTextStyles.button.copyWith(
                color: AppColors.statusRedAccent,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final (signedIn, email) = context.select<AuthProvider, (bool, String?)>(
      (a) => (a.isSignedIn, a.user?.email),
    );

    // Sin sesión: botón directo al login (la pantalla ya explica que es
    // opcional y que sirve para respaldar en la nube).
    if (!signedIn) {
      return Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Center(
          child: NeoChip(
            label: 'Iniciar sesión',
            icon: Icons.person_outline_rounded,
            selected: false,
            onTap: () => Navigator.of(context).push(LoginScreen.route()),
          ),
        ),
      );
    }

    return PopupMenuButton<void>(
      tooltip: 'Cuenta',
      icon: const Icon(Icons.account_circle_rounded),
      color: AppColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.inkBorder, width: 2),
      ),
      itemBuilder: (_) => [
        PopupMenuItem<void>(
          enabled: false,
          child: Text(email ?? 'Tu cuenta', style: AppTextStyles.label),
        ),
        PopupMenuItem<void>(
          enabled: false,
          child: _SyncStatusLine(sync: context.read<SyncWorker>()),
        ),
        PopupMenuItem<void>(
          onTap: () => context.read<SyncWorker>().sync(),
          child: Row(
            children: [
              Icon(Icons.sync_rounded, color: AppColors.inkBorder, size: 20),
              const SizedBox(width: 10),
              Text('Respaldar ahora', style: AppTextStyles.body),
            ],
          ),
        ),
        PopupMenuItem<void>(
          onTap: () => _confirmSignOut(context),
          child: Row(
            children: [
              Icon(Icons.logout_rounded, color: AppColors.inkBorder, size: 20),
              const SizedBox(width: 10),
              Text('Cerrar sesión', style: AppTextStyles.body),
            ],
          ),
        ),
      ],
    );
  }
}

/// Estado del respaldo en Supabase dentro del menú de la cuenta.
class _SyncStatusLine extends StatelessWidget {
  const _SyncStatusLine({required this.sync});

  final SyncWorker sync;

  static String _ago(DateTime when) {
    final diff = DateTime.now().difference(when);
    if (diff.inMinutes < 1) return 'hace un momento';
    if (diff.inMinutes < 60) return 'hace ${diff.inMinutes} min';
    if (diff.inHours < 24) return 'hace ${diff.inHours} h';
    final d = when.day.toString().padLeft(2, '0');
    final m = when.month.toString().padLeft(2, '0');
    return 'el $d/$m';
  }

  @override
  Widget build(BuildContext context) {
    // El menú no se redibuja solo: escucha al worker mientras está abierto.
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) {
        final last = sync.lastSyncedAt;
        final (IconData icon, String text) = switch (sync.status) {
          SyncStatus.syncing => (Icons.cloud_sync_rounded, 'Respaldando…'),
          SyncStatus.offline => (
            Icons.cloud_off_rounded,
            'Sin conexión: se respalda al volver',
          ),
          SyncStatus.error => (
            Icons.error_outline_rounded,
            sync.rejectedCount > 0
                ? sync.lastError ?? 'No se pudo respaldar todo'
                : 'No se pudo respaldar',
          ),
          SyncStatus.idle => (
            Icons.cloud_done_rounded,
            last == null ? 'Aún sin respaldar' : 'Respaldado ${_ago(last)}',
          ),
        };
        return Row(
          children: [
            Icon(icon, color: AppColors.textMuted, size: 20),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                text,
                style: AppTextStyles.label,
                softWrap: true,
              ),
            ),
          ],
        );
      },
    );
  }
}
