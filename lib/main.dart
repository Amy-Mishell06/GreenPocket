import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/core/design_system/design_system.dart';
import 'package:green_pocket/core/network/supabase_config.dart';
import 'package:green_pocket/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:green_pocket/features/auth/presentation/providers/auth_provider.dart';
import 'package:green_pocket/features/auth/presentation/screens/login_screen.dart';
import 'package:green_pocket/features/cycle_plan/presentation/screens/cycle_setup_screen.dart';
import 'package:green_pocket/features/expenses/data/datasources/location_data_source.dart';
import 'package:green_pocket/features/expenses/data/datasources/receipt_ocr_data_source.dart';
import 'package:green_pocket/features/expenses/data/datasources/speech_data_source.dart';
import 'package:green_pocket/features/expenses/data/repositories/expense_repository_impl.dart';
import 'package:green_pocket/features/expenses/data/repositories/leak_zone_repository_impl.dart';
import 'package:green_pocket/features/expenses/domain/usecases/add_expense.dart';
import 'package:green_pocket/features/expenses/presentation/providers/expenses_provider.dart';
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
  final budgetRepository = BudgetRepositoryImpl(db.cyclesDao);
  final expenseRepository = ExpenseRepositoryImpl(db.expensesDao);
  final leakZoneRepository = LeakZoneRepositoryImpl(db.leakZonesDao);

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

/// Muestra la configuración del ciclo la primera vez y luego el Dashboard.
class _AppGate extends StatelessWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context) {
    // Sin sesión: primero inicia sesión (correo o Google).
    final signedIn = context.select<AuthProvider, bool>((a) => a.isSignedIn);
    if (!signedIn) return const LoginScreen();

    final (isLoading, hasCycle) = context.select<TrafficEngineProvider, (bool, bool)>(
      (e) => (e.isLoading, e.hasCycle),
    );

    if (isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.inkBorder),
        ),
      );
    }
    return hasCycle ? const DashboardScreen() : const CycleSetupScreen();
  }
}