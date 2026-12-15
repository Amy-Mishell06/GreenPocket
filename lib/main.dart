import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/core/design_system/design_system.dart';
import 'package:green_pocket/core/network/supabase_config.dart';
import 'package:green_pocket/core/session/owner_scope.dart';
import 'package:green_pocket/core/session/owner_session.dart';
import 'package:green_pocket/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:green_pocket/features/auth/presentation/providers/auth_provider.dart';
import 'package:green_pocket/features/cycle_plan/presentation/screens/cycle_setup_screen.dart';
import 'package:green_pocket/features/expenses/data/datasources/location_data_source.dart';
import 'package:green_pocket/features/expenses/data/datasources/receipt_ocr_data_source.dart';
import 'package:green_pocket/features/expenses/data/datasources/speech_data_source.dart';
import 'package:green_pocket/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:green_pocket/features/expenses/data/repositories/leak_zone_repository_impl.dart';
import 'package:green_pocket/features/expenses/domain/usecases/add_expense.dart';
import 'package:green_pocket/features/expenses/presentation/providers/expenses_provider.dart';
import 'package:green_pocket/features/splash/presentation/splash_screen.dart';
import 'package:green_pocket/features/stats/presentation/providers/stats_provider.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/presentation/providers/traffic_engine_provider.dart';
import 'package:green_pocket/features/traffic_engine/presentation/screens/dashboard_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Supabase Auth: recupera la sesión guardada (funciona sin internet) y
  // escucha el deep link greenpocket://login-callback (correo y Google).
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );
  final authRepository = SupabaseAuthRepository(Supabase.instance.client.auth);

  // Capa de datos: Drift es la única fuente de verdad (ADR-001).
  // PENDIENTE (Carlos): SyncWorker hacia Supabase (docs/04_SUPABASE.md).
  final db = AppDatabase();

  // A8: cada cuenta ve solo sus datos. Lo registrado sin cuenta pasa a la
  // cuenta al iniciar sesión.
  final ownerScope = OwnerScope();
  await OwnerSession(
    scope: ownerScope,
    claimGuestData: db.claimGuestData,
  ).start(
    initial: authRepository.currentUser?.id,
    changes: authRepository.watchUser().map((user) => user?.id),
  );

  final budgetRepository = BudgetRepositoryImpl(db.cyclesDao, scope: ownerScope);
  final expenseRepository = ExpenseRepositoryImpl(db.expensesDao, scope: ownerScope);
  final leakZoneRepository = LeakZoneRepositoryImpl(
    db.leakZonesDao,
    scope: ownerScope,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>(
          create: (_) => AuthProvider(authRepository)..init(),
        ),
        Provider<SpeechDataSource>(create: (_) => SpeechDataSource()),
        Provider<ReceiptOcrDataSource>(create: (_) => ReceiptOcrDataSource()),
        ChangeNotifierProvider<TrafficEngineProvider>(
          create: (_) => TrafficEngineProvider(
            budgetRepository: budgetRepository,
            expenseRepository: expenseRepository,
          )..init(),
        ),
        ChangeNotifierProvider<StatsProvider>(
          create: (context) => StatsProvider(
            expenseRepository: expenseRepository,
            engine: context.read<TrafficEngineProvider>(),
          )..init(),
        ),
        ChangeNotifierProvider<ExpensesProvider>(
          create: (context) => ExpensesProvider(
            addExpense: AddExpense(expenseRepository, leakZoneRepository),
            expenseRepository: expenseRepository,
            leakZoneRepository: leakZoneRepository,
            location: LocationDataSource(),
            engine: context.read<TrafficEngineProvider>(),
          )..init(),
        ),
      ],
      child: const GreenPocketApp(),
    ),
  );
}

class GreenPocketApp extends StatelessWidget {
  const GreenPocketApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GreenPocket',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const _AppGate(),
    );
  }
}

/// Splash mientras Drift carga (mínimo 1.6 s); luego la configuración del
/// ciclo la primera vez o el Dashboard si ya hay un ciclo.
class _AppGate extends StatefulWidget {
  const _AppGate();

  @override
  State<_AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<_AppGate> {
  bool _splashDone = false;

  @override
  Widget build(BuildContext context) {
    // Login diferido: no se pide cuenta para usar la app; se ofrece desde el
    // menú de cuenta del Dashboard para respaldar en la nube.
    final (isLoading, hasCycle) = context
        .select<TrafficEngineProvider, (bool, bool)>(
          (e) => (e.isLoading, e.hasCycle),
        );

    final Widget child;
    if (!_splashDone || isLoading) {
      // Si Drift tarda más que la animación, el splash queda en su último
      // cuadro hasta que haya datos.
      child = SplashScreen(
        key: const ValueKey('splash'),
        onFinished: () => setState(() => _splashDone = true),
      );
    } else {
      child = hasCycle
          ? const DashboardScreen(key: ValueKey('dashboard'))
          : const CycleSetupScreen(key: ValueKey('setup'));
    }
    return AnimatedSwitcher(
      duration: NeoMotion.of(context, NeoMotion.slow),
      switchInCurve: Curves.easeOutCubic,
      child: child,
    );
  }
}