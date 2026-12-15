import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../expenses/domain/entities/expense.dart';
import '../../../expenses/domain/repositories/i_expense_repository.dart';
import '../../../traffic_engine/presentation/providers/traffic_engine_provider.dart';
import '../../domain/weekly_report.dart';

/// Estadísticas semanales (C11): gasto, ingresos y ahorro por semana, por
/// categoría y las pistas del detective Mochi. Se recalcula cuando cambian
/// los movimientos o el presupuesto activo.
class StatsProvider extends ChangeNotifier {
  final IExpenseRepository _expenses;
  final TrafficEngineProvider _engine;
  final BuildWeeklyReport _build;
  final DateTime Function() _clock;
  final int weeks;

  StatsProvider({
    required IExpenseRepository expenseRepository,
    required TrafficEngineProvider engine,
    BuildWeeklyReport build = const BuildWeeklyReport(),
    DateTime Function()? clock,
    this.weeks = 6,
  }) : _expenses = expenseRepository,
       _engine = engine,
       _build = build,
       _clock = clock ?? DateTime.now;

  StreamSubscription<List<Expense>>? _sub;
  List<Expense> _movements = const [];
  WeeklyReport? _report;
  DateTime? _since;

  WeeklyReport? get report => _report;

  void init() {
    _engine.addListener(_recompute);
    _subscribe();
  }

  void _subscribe() {
    final since = BuildWeeklyReport.firstDay(_clock(), weeks: weeks);
    if (_since == since && _sub != null) return;
    _since = since;
    _sub?.cancel();
    _sub = _expenses.watchSince(since).listen((list) {
      _movements = list;
      _recompute();
    });
  }

  void _recompute() {
    // Si cambió la semana (app abierta varios días), se amplía la consulta.
    _subscribe();
    _report = _build(
      movements: _movements,
      today: _clock(),
      cycle: _engine.cycle,
      weeks: weeks,
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _engine.removeListener(_recompute);
    _sub?.cancel();
    super.dispose();
  }
}
