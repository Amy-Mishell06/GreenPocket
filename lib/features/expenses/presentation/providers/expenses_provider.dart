import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/expense_categories.dart';
import '../../../../core/utils/geo_utils.dart';
import '../../../traffic_engine/presentation/providers/traffic_engine_provider.dart';
import '../../data/datasources/location_data_source.dart';
import '../../domain/entities/expense.dart';
import '../../domain/entities/leak_zone.dart';
import '../../domain/repositories/i_expense_repository.dart';
import '../../domain/repositories/i_leak_zone_repository.dart';
import '../../domain/usecases/add_expense.dart';
import '../../domain/usecases/detect_leak_zone.dart';

/// Registro de gastos y Zonas de Fuga.
class ExpensesProvider extends ChangeNotifier {
  final AddExpense _addExpense;
  final IExpenseRepository _expenseRepository;
  final ILeakZoneRepository _leakZoneRepository;
  final LocationDataSource _location;
  final TrafficEngineProvider _engine;
  final FindLeakZoneAt _findZone;
  final LeakZoneWindow _window;
  final Uuid _uuid;

  ExpensesProvider({
    required AddExpense addExpense,
    required IExpenseRepository expenseRepository,
    required ILeakZoneRepository leakZoneRepository,
    required LocationDataSource location,
    required TrafficEngineProvider engine,
    FindLeakZoneAt findZone = const FindLeakZoneAt(),
    LeakZoneWindow window = const LeakZoneWindow(),
    Uuid uuid = const Uuid(),
  })  : _addExpense = addExpense,
        _expenseRepository = expenseRepository,
        _leakZoneRepository = leakZoneRepository,
        _location = location,
        _engine = engine,
        _findZone = findZone,
        _window = window,
        _uuid = uuid;

  StreamSubscription<List<LeakZone>>? _zonesSub;
  List<LeakZone> _zones = const [];
  LeakZone? _currentZone;
  GeoPoint? _lastPoint;
  String? _cycleId;

  /// Desde cuándo cuentan las zonas: inicio del ciclo, máximo 30 días (A2).
  DateTime? get _since {
    final cycle = _engine.cycle;
    if (cycle == null) return null;
    return _window(cycleStart: cycle.startDate, now: DateTime.now());
  }

  /// Solo las zonas activas del ciclo actual (las caducadas no se muestran).
  List<LeakZone> get zones {
    final since = _since;
    if (since == null) return const [];
    return [for (final z in _zones) if (z.isActiveSince(since)) z];
  }

  /// Zona de Fuga donde está el usuario ahora mismo (alerta preventiva).
  LeakZone? get currentZone => _currentZone;

  Expense? _lastSaved;

  /// Último gasto registrado en esta sesión (para que Mochi reaccione:
  /// atrapa una moneda o se sobresalta si rompió el margen).
  Expense? get lastSaved => _lastSaved;

  void init() {
    _zonesSub ??= _leakZoneRepository.watchZones().listen((z) {
      _zones = z;
      _refreshCurrentZone();
      notifyListeners();
    });
    _cycleId = _engine.cycle?.id;
    _engine.addListener(_onEngineChanged);
  }

  /// Al empezar un ciclo nuevo, la alerta del ciclo anterior desaparece.
  void _onEngineChanged() {
    final id = _engine.cycle?.id;
    if (id == _cycleId) return;
    _cycleId = id;
    _refreshCurrentZone();
    notifyListeners();
  }

  void _refreshCurrentZone() {
    final point = _lastPoint;
    _currentZone = point == null ? null : _findZone(point, zones);
  }

  /// Obtiene la ubicación y revisa si el usuario está en una Zona de Fuga.
  Future<GeoPoint?> locate() async {
    final point = await _location.currentPoint();
    _lastPoint = point;
    _refreshCurrentZone();
    notifyListeners();
    return point;
  }

  Future<AddExpenseResult> save({
    required double amount,
    required ExpenseCategory category,
    required String description,
    required ExpenseSource source,
    GeoPoint? point,
    ExpenseKind kind = ExpenseKind.expense,
  }) async {
    final cycle = _engine.cycle;
    if (cycle == null) {
      throw StateError('No hay un presupuesto activo para registrar el gasto.');
    }
    if (_engine.cycleEnded) {
      throw StateError('Tu presupuesto ya terminó. Crea uno nuevo para registrar gastos.');
    }

    // Un ingreso (A5) nunca rompe el margen ni cuenta para Zonas de Fuga.
    final isIncome = kind == ExpenseKind.income;

    // ¿Este gasto hace que el día supere la cuota segura?
    final simulation = isIncome ? null : _engine.simulate(amount);
    final brokeMargin = (simulation?.after.overToday ?? 0) > 0.004;

    final fallbackTitle = isIncome ? 'Ingreso' : category.label;
    final expense = Expense(
      id: _uuid.v4(),
      cycleId: cycle.id,
      amount: amount,
      category: isIncome ? ExpenseCategory.other : category,
      description: description.trim().isEmpty ? fallbackTitle : description.trim(),
      source: source,
      spentAt: DateTime.now(),
      latitude: isIncome ? null : point?.latitude,
      longitude: isIncome ? null : point?.longitude,
      brokeMargin: brokeMargin,
      kind: kind,
    );
    final result = await _addExpense(expense, since: _since);
    _lastSaved = expense;
    notifyListeners();
    return result;
  }

  Future<void> delete(String id) {
    _engine.removeExpenseLocally(id);
    return _expenseRepository.deleteExpense(id);
  }

  Future<void> restore(String id) => _expenseRepository.restoreExpense(id);

  @override
  void dispose() {
    _engine.removeListener(_onEngineChanged);
    _zonesSub?.cancel();
    super.dispose();
  }
}