import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../expenses/domain/entities/expense.dart';
import '../../../expenses/domain/repositories/i_expense_repository.dart';
import '../../domain/entities/budget_cycle.dart';
import '../../domain/entities/commitment.dart';
import '../../domain/entities/compensation_mode.dart';
import '../../domain/entities/leftover_mode.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/entities/compensation_plan.dart';
import '../../domain/entities/cycle_summary.dart';
import '../../domain/entities/savings_goal_progress.dart';
import '../../domain/entities/traffic_status.dart';
import '../../domain/entities/what_if_result.dart';
import '../../domain/repositories/i_budget_repository.dart';
import '../../domain/usecases/calculate_recovery.dart';
import '../../domain/usecases/evaluate_traffic_status.dart';
import '../../domain/usecases/simulate_what_if.dart';
import '../../domain/usecases/track_savings_goal.dart';

/// Motor financiero de la app. Toda la lógica del semáforo pasa por aquí;
/// los widgets solo leen con `Selector` para no reconstruir de más.
class TrafficEngineProvider extends ChangeNotifier {
  final IBudgetRepository _budgetRepository;
  final IExpenseRepository _expenseRepository;
  final EvaluateTrafficStatus _evaluate;
  final CalculateRecovery _recovery;
  final SimulateWhatIf _simulate;
  final TrackSavingsGoal _trackGoal;
  final DateTime Function() _clock;
  final Uuid _uuid;

  TrafficEngineProvider({
    required IBudgetRepository budgetRepository,
    required IExpenseRepository expenseRepository,
    EvaluateTrafficStatus evaluate = const EvaluateTrafficStatus(),
    CalculateRecovery recovery = const CalculateRecovery(),
    SimulateWhatIf simulate = const SimulateWhatIf(),
    TrackSavingsGoal trackGoal = const TrackSavingsGoal(),
    DateTime Function()? clock,
    Uuid uuid = const Uuid(),
  }) : _budgetRepository = budgetRepository,
       _expenseRepository = expenseRepository,
       _evaluate = evaluate,
       _recovery = recovery,
       _simulate = simulate,
       _trackGoal = trackGoal,
       _clock = clock ?? DateTime.now,
       _uuid = uuid;

  StreamSubscription<BudgetCycle?>? _cycleSub;
  StreamSubscription<List<Expense>>? _expensesSub;
  StreamSubscription<List<Commitment>>? _commitmentsSub;
  Timer? _midnightTimer;

  bool _isLoading = true;
  BudgetCycle? _cycle;
  List<Expense> _expenses = const [];
  List<Commitment> _commitments = const [];
  CycleSummary? _summary;
  List<CompensationPlan> _plans = const [];
  SavingsGoalProgress? _goalProgress;
  bool _cycleEnded = false;

  bool get isLoading => _isLoading;
  bool get hasCycle => _cycle != null;
  BudgetCycle? get cycle => _cycle;

  /// true cuando ya pasó el último día del ciclo: no se registran más gastos
  /// en él y la app invita a empezar uno nuevo.
  bool get cycleEnded => _cycleEnded;
  List<Expense> get expenses => _expenses;

  /// Compromisos fijos apartados al iniciar el ciclo activo.
  List<Commitment> get commitments => _commitments;

  /// Compromiso que parece ser [text] (p. ej. "Netflix"), para avisar que ya
  /// está apartado y no hace falta registrarlo como gasto.
  Commitment? commitmentMatching(String text) {
    for (final c in _commitments) {
      if (c.matches(text)) return c;
    }
    return null;
  }

  CycleSummary? get summary => _summary;
  TrafficStatus get status => _summary?.status ?? TrafficStatus.green;

  /// Destino del sobrante del ciclo activo (A6).
  LeftoverMode get leftover => _cycle?.leftover ?? LeftoverMode.savings;

  /// Avance de la meta de ahorro (A7); null si el ciclo no tiene meta.
  SavingsGoalProgress? get goalProgress => _goalProgress;

  /// Ingresos del ciclo hasta hoy (A5).
  double get income => _summary?.income ?? 0;

  /// Planes para recuperar lo gastado de más (vacío si todo va bien).
  List<CompensationPlan> get plans => _plans;

  void init() {
    _cycleSub ??= _budgetRepository.watchActiveCycle().listen(_onCycle);
  }

  void _onCycle(BudgetCycle? cycle) {
    final cycleChanged = cycle?.id != _cycle?.id;
    _cycle = cycle;
    _isLoading = false;

    if (cycleChanged) {
      _expensesSub?.cancel();
      _expensesSub = null;
      _expenses = const [];
      _commitmentsSub?.cancel();
      _commitmentsSub = null;
      _commitments = const [];
      if (cycle != null) {
        _commitmentsSub = _budgetRepository.watchCommitments(cycle.id).listen((
          list,
        ) {
          _commitments = list;
          notifyListeners();
        });
        _expensesSub = _expenseRepository.watchExpenses(cycle.id).listen((
          list,
        ) {
          _expenses = list;
          _recompute();
        });
      }
    }
    _recompute();
  }

  /// Quita un gasto de la lista al instante (antes de que Drift confirme el
  /// borrado) para que la animación de deslizar no deje el widget colgado.
  void removeExpenseLocally(String id) {
    _expenses = _expenses.where((e) => e.id != id).toList();
    _recompute();
  }

  /// Vuelve a calcular el día (por ejemplo, al volver a la app tras medianoche).
  void refreshDay() => _recompute();

  void _recompute() {
    final cycle = _cycle;
    if (cycle == null) {
      _summary = null;
      _plans = const [];
      _goalProgress = null;
      _cycleEnded = false;
      notifyListeners();
      return;
    }

    final today = _clock();
    final spending = _splitSpending(today);
    _cycleEnded = cycle.hasEndedBy(today);
    _summary = _evaluate(
      cycle: cycle,
      spentBeforeToday: spending.before,
      spentToday: spending.today,
      today: today,
      spentByDay: spending.byDay,
      incomeByDay: spending.incomeByDay,
    );
    _plans = _cycleEnded
        ? const []
        : _recovery(cycle: cycle, summary: _summary!, today: today);
    _goalProgress = _trackGoal(cycle: cycle, summary: _summary!, today: today);
    _scheduleMidnightRefresh(today);
    notifyListeners();
  }

  /// Recalcula solo al cambiar de día aunque la app siga abierta.
  void _scheduleMidnightRefresh(DateTime now) {
    _midnightTimer?.cancel();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _midnightTimer = Timer(
      nextDay.difference(now) + const Duration(seconds: 1),
      _recompute,
    );
  }

  /// Gasto antes de hoy, gasto de hoy, gasto por día (para el Modo Express)
  /// e ingresos por día hasta hoy (A5).
  ({
    double before,
    double today,
    Map<DateTime, double> byDay,
    Map<DateTime, double> incomeByDay,
  }) _splitSpending(DateTime now) {
    final today = BudgetCycle.dateOnly(now);
    var before = 0.0;
    var todaySpent = 0.0;
    final byDay = <DateTime, double>{};
    final incomeByDay = <DateTime, double>{};
    for (final e in _expenses) {
      final day = BudgetCycle.dateOnly(e.spentAt);
      // Los ingresos no son gasto: suben la cuota de ese día en adelante.
      if (e.isIncome) {
        if (!day.isAfter(today)) {
          incomeByDay[day] = (incomeByDay[day] ?? 0) + e.amount;
        }
        continue;
      }
      if (day == today) {
        todaySpent += e.amount;
      } else if (day.isBefore(today)) {
        before += e.amount;
        byDay[day] = (byDay[day] ?? 0) + e.amount;
      }
    }
    return (
      before: before,
      today: todaySpent,
      byDay: byDay,
      incomeByDay: incomeByDay,
    );
  }

  /// Simula un gasto hipotético sin guardarlo (What-if).
  WhatIfResult? simulate(double amount) {
    final cycle = _cycle;
    if (cycle == null) return null;
    final today = _clock();
    final spending = _splitSpending(today);
    return _simulate(
      cycle: cycle,
      spentBeforeToday: spending.before,
      spentToday: spending.today,
      amount: amount,
      today: today,
      spentByDay: spending.byDay,
      incomeByDay: spending.incomeByDay,
    );
  }

  /// [leftover]: qué pasa con lo que sobra cada día (A6). Se elige una vez
  /// al crear el ciclo; por defecto va al Ahorro Base.
  /// [savingsGoal]: meta de ahorro que se aparta al inicio (A7). Nunca pasa
  /// de lo que queda libre después de los compromisos.
  Future<void> startCycle({
    required double budget,
    required DateTime start,
    required DateTime end,
    required CompensationMode mode,
    UserProfile? profile,
    List<Commitment> commitments = const [],
    LeftoverMode leftover = LeftoverMode.savings,
    double savingsGoal = 0,
  }) {
    return _budgetRepository.startCycle(
      _buildCycle(
        id: _uuid.v4(),
        budget: budget,
        start: start,
        end: end,
        mode: mode,
        profile: profile,
        commitments: commitments,
        leftover: leftover,
        savingsGoal: savingsGoal,
      ),
      commitments: commitments,
    );
  }

  /// Cambia el presupuesto activo sin perder sus gastos (C8). La fecha de
  /// inicio no cambia; la de fin no puede quedar antes de hoy.
  Future<void> updateCycle({
    required double budget,
    required DateTime end,
    required CompensationMode mode,
    UserProfile? profile,
    List<Commitment> commitments = const [],
    LeftoverMode leftover = LeftoverMode.savings,
    double savingsGoal = 0,
  }) async {
    final current = _cycle;
    if (current == null) return;
    final today = BudgetCycle.dateOnly(_clock());
    final lastDay = BudgetCycle.dateOnly(end).isBefore(today)
        ? DateTime(today.year, today.month, today.day)
        : end;
    await _budgetRepository.updateCycle(
      _buildCycle(
        id: current.id,
        budget: budget,
        start: current.startDate,
        end: lastDay,
        mode: mode,
        profile: profile ?? current.profile,
        commitments: commitments,
        leftover: leftover,
        savingsGoal: savingsGoal,
      ),
      commitments: commitments,
    );
  }

  BudgetCycle _buildCycle({
    required String id,
    required double budget,
    required DateTime start,
    required DateTime end,
    required CompensationMode mode,
    required UserProfile? profile,
    required List<Commitment> commitments,
    required LeftoverMode leftover,
    required double savingsGoal,
  }) {
    final days = BudgetCycle(
      id: id,
      budget: budget,
      startDate: start,
      endDate: end,
    ).totalDays;
    final reserved = commitments.fold<double>(
      0,
      (sum, c) => sum + c.totalFor(days, start: start),
    );
    final free = budget - reserved > 0 ? budget - reserved : 0.0;
    return BudgetCycle(
      id: id,
      budget: budget,
      startDate: start,
      endDate: end,
      mode: mode,
      profile: profile,
      reserved: reserved,
      leftover: leftover,
      savingsGoal: savingsGoal.clamp(0, free).toDouble(),
    );
  }

  Future<void> changeMode(CompensationMode mode) async {
    final cycle = _cycle;
    if (cycle == null || cycle.mode == mode) return;
    await _budgetRepository.changeCompensationMode(cycle.id, mode);
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    _cycleSub?.cancel();
    _expensesSub?.cancel();
    _commitmentsSub?.cancel();
    super.dispose();
  }
}