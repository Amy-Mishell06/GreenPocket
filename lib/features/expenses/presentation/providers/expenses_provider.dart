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
  final Uuid _uuid;

  ExpensesProvider({
    required AddExpense addExpense,
    required IExpenseRepository expenseRepository,
    required ILeakZoneRepository leakZoneRepository,
    required LocationDataSource location,
    required TrafficEngineProvider engine,
    FindLeakZoneAt findZone = const FindLeakZoneAt(),
    Uuid uuid = const Uuid(),
  })  : _addExpense = addExpense,
        _expenseRepository = expenseRepository,
        _leakZoneRepository = leakZoneRepository,
        _location = location,
        _engine = engine,
        _findZone = findZone,
        _uuid = uuid;

  StreamSubscription<List<LeakZone>>? _zonesSub;
  List<LeakZone> _zones = const [];
  LeakZone? _currentZone;

  List<LeakZone> get zones => _zones;

  /// Zona de Fuga donde está el usuario ahora mismo (alerta preventiva).
  LeakZone? get currentZone => _currentZone;

  Expense? _lastSaved;

  /// Último gasto registrado en esta sesión (para que Mochi reaccione:
  /// atrapa una moneda o se sobresalta si rompió el margen).
  Expense? get lastSaved => _lastSaved;

  void init() {
    _zonesSub ??= _leakZoneRepository.watchZones().listen((z) {
      _zones = z;
      notifyListeners();
    });
  }

  /// Obtiene la ubicación y revisa si el usuario está en una Zona de Fuga.
  Future<GeoPoint?> locate() async {
    final point = await _location.currentPoint();
    _currentZone = point == null ? null : _findZone(point, _zones);
    notifyListeners();
    return point;
  }

  Future<AddExpenseResult> save({
    required double amount,
    required ExpenseCategory category,
    required String description,
    required ExpenseSource source,
    GeoPoint? point,
  }) async {
    final cycle = _engine.cycle;
    if (cycle == null) {
      throw StateError('No hay un ciclo activo para registrar el gasto.');
    }
    if (_engine.cycleEnded) {
      throw StateError('Tu ciclo ya terminó. Empieza uno nuevo para registrar gastos.');
    }

    // ¿Este gasto hace que el día supere la cuota segura?
    final simulation = _engine.simulate(amount);
    final brokeMargin = (simulation?.after.overToday ?? 0) > 0.004;

    final expense = Expense(
      id: _uuid.v4(),
      cycleId: cycle.id,
      amount: amount,
      category: category,
      description: description.trim().isEmpty ? category.label : description.trim(),
      source: source,
      spentAt: DateTime.now(),
      latitude: point?.latitude,
      longitude: point?.longitude,
      brokeMargin: brokeMargin,
    );
    final result = await _addExpense(expense);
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
    _zonesSub?.cancel();
    super.dispose();
  }
}