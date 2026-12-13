import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/core/design_system/design_system.dart';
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

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Capa de datos: Drift es la única fuente de verdad (ADR-001).
  // PENDIENTE (Carlos): inicializar Supabase y el SyncWorker aquí.
  final db = AppDatabase();
  final budgetRepository = BudgetRepositoryImpl(db.cyclesDao);
  final expenseRepository = ExpenseRepositoryImpl(db.expensesDao);
  final leakZoneRepository = LeakZoneRepositoryImpl(db.leakZonesDao);

  runApp(
    MultiProvider(
      providers: [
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