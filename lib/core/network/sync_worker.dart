import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import '../session/owner_scope.dart';
import 'sync_mappers.dart';
import 'sync_remote.dart';

enum SyncStatus {
  /// Sin pendientes o última sincronización correcta.
  idle,
  syncing,

  /// No se pudo llegar al servidor; se reintenta en la próxima ocasión.
  offline,

  /// El servidor rechazó algo (ver [SyncWorker.lastError]).
  error,
}

/// Respaldo en Supabase (ADR-001, contrato en docs/04_SUPABASE.md, sección 4).
///
/// Drift sigue siendo la única fuente de verdad: la app nunca espera a la red.
/// Este worker solo copia en segundo plano.
/// - **Subida:** filas con `is_synced = false` de la cuenta con sesión, en el
///   orden budget_cycles → cycle_commitments → expenses → leak_zones.
/// - **Bajada:** filas con `updated_at` posterior a la última marca recibida,
///   guardadas como de la cuenta actual y con `is_synced = true`.
/// - **Conflictos:** gana el `updated_at` más reciente (el trigger del
///   servidor hace lo mismo al subir).
///
/// Corre al abrir la app y al iniciar sesión ([start]), al volver a la app y
/// al tocar "Respaldar ahora" ([sync]), y unos segundos después de cada cambio
/// local ([pushPending]).
class SyncWorker extends ChangeNotifier {
  static const tables = [
    'budget_cycles',
    'cycle_commitments',
    'expenses',
    'leak_zones',
  ];

  final AppDatabase _db;
  final ISyncRemote _remote;
  final SharedPreferences _prefs;
  final OwnerScope _scope;

  /// Usuario con sesión en el cliente de Supabase (null = sin sesión).
  final String? Function() _sessionUserId;
  final Duration _debounce;
  final int _batchSize;
  final int _pageSize;
  final DateTime Function() _clock;

  SyncWorker({
    required AppDatabase db,
    required ISyncRemote remote,
    required SharedPreferences prefs,
    required OwnerScope scope,
    required String? Function() sessionUserId,
    Duration debounce = const Duration(seconds: 4),
    int batchSize = 200,
    int pageSize = 500,
    DateTime Function() clock = DateTime.now,
  }) : _db = db,
       _remote = remote,
       _prefs = prefs,
       _scope = scope,
       _sessionUserId = sessionUserId,
       _debounce = debounce,
       _batchSize = batchSize,
       _pageSize = pageSize,
       _clock = clock;

  SyncStatus _status = SyncStatus.idle;
  String? _lastError;
  int _rejected = 0;

  SyncStatus get status => _status;
  String? get lastError => _lastError;

  /// Filas que el servidor no aceptó en la última vuelta (siguen pendientes).
  int get rejectedCount => _rejected;

  /// Última sincronización completa de la cuenta actual.
  DateTime? get lastSyncedAt {
    final owner = _scope.ownerId;
    if (owner == null) return null;
    final raw = _prefs.getString(_lastKey(owner));
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  static String cursorKey(String owner, String table) =>
      'sync_cursor_${owner}_$table';
  static String _lastKey(String owner) => 'sync_last_$owner';

  // ---------------------------------------------------------------------------
  // Disparadores
  // ---------------------------------------------------------------------------

  StreamSubscription<Set<TableUpdate>>? _changes;
  Timer? _timer;
  String? _lastOwner;

  /// Empieza a escuchar la sesión y los cambios locales. Si ya hay sesión,
  /// sincroniza de una vez.
  void start() {
    if (_changes != null) return;
    _lastOwner = _scope.ownerId;
    _scope.addListener(_onOwnerChanged);
    _changes = _db
        .tableUpdates(
          TableUpdateQuery.onAllTables([
            _db.budgetCycles,
            _db.cycleCommitments,
            _db.expenses,
            _db.leakZones,
          ]),
        )
        .listen((_) {
          _timer?.cancel();
          _timer = Timer(_debounce, pushPending);
        });
    if (_lastOwner != null) unawaited(sync());
  }

  void _onOwnerChanged() {
    final owner = _scope.ownerId;
    if (owner == _lastOwner) return;
    _lastOwner = owner;
    _status = SyncStatus.idle;
    _lastError = null;
    _rejected = 0;
    notifyListeners();
    // OwnerSession cambia la cuenta después de pasarle los datos de invitado:
    // se suben esos datos y se bajan los que la cuenta ya tenía.
    if (owner != null) unawaited(sync());
  }

  /// Sube lo pendiente y baja lo nuevo.
  Future<void> sync() => _schedule(pull: true);

  /// Solo sube, y solo si hay algo pendiente (tras un cambio local).
  Future<void> pushPending() => _schedule(pull: false);

  Future<void>? _running;
  bool _again = false;
  bool _againPull = false;

  /// Una vuelta a la vez: lo que se pide mientras corre se hace al terminar.
  Future<void> _schedule({required bool pull}) {
    final running = _running;
    if (running != null) {
      _again = true;
      _againPull |= pull;
      return running;
    }
    return _running = _loop(pull);
  }

  Future<void> _loop(bool pull) async {
    try {
      var withPull = pull;
      while (true) {
        _again = false;
        _againPull = false;
        await _run(withPull);
        if (!_again) break;
        withPull = _againPull;
      }
    } finally {
      _running = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Una vuelta
  // ---------------------------------------------------------------------------

  Future<void> _run(bool pull) async {
    final owner = _scope.ownerId;
    // Sin cuenta no hay respaldo; las políticas RLS exigen sesión.
    if (owner == null || _sessionUserId() != owner) return;
    if (!pull && !await _hasPending(owner)) return;

    _status = SyncStatus.syncing;
    notifyListeners();
    try {
      final rejected = await _push(owner);
      if (pull) {
        await _pull(owner);
        await _prefs.setString(_lastKey(owner), SyncMappers.utc(_clock()));
      }
      _rejected = rejected;
      if (rejected > 0) {
        _status = SyncStatus.error;
        _lastError = rejected == 1
            ? 'Un registro no se pudo respaldar.'
            : '$rejected registros no se pudieron respaldar.';
      } else {
        _status = SyncStatus.idle;
        _lastError = null;
      }
    } on _OwnerChanged {
      // Se cerró o cambió la sesión a mitad de camino: se deja para después.
      _status = SyncStatus.idle;
    } on SyncRejected catch (e) {
      _status = SyncStatus.error;
      _lastError = e.message;
      debugPrint('SyncWorker: $e');
    } catch (e) {
      // Sin internet, tiempo agotado, sesión vencida sin conexión…
      _status = SyncStatus.offline;
      _lastError = e.toString();
      debugPrint('SyncWorker sin conexión: $e');
    }
    notifyListeners();
  }

  void _checkOwner(String owner) {
    if (_scope.ownerId != owner || _sessionUserId() != owner) {
      throw const _OwnerChanged();
    }
  }

  // ---------------------------------------------------------------------------
  // Subida
  // ---------------------------------------------------------------------------

  Future<List<CycleRow>> _pendingCycles(String owner) =>
      (_db.select(_db.budgetCycles)..where(
            (c) => c.isSynced.equals(false) & c.ownerId.equals(owner),
          ))
          .get();

  /// Los compromisos no guardan dueño: son de la cuenta dueña de su ciclo.
  Future<List<CommitmentRow>> _pendingCommitments(String owner) async {
    final query = _db.select(_db.cycleCommitments).join([
      innerJoin(
        _db.budgetCycles,
        _db.budgetCycles.id.equalsExp(_db.cycleCommitments.cycleId),
      ),
    ])..where(
        _db.cycleCommitments.isSynced.equals(false) &
            _db.budgetCycles.ownerId.equals(owner),
      );
    final rows = await query.get();
    return [for (final r in rows) r.readTable(_db.cycleCommitments)];
  }

  Future<List<ExpenseRow>> _pendingExpenses(String owner) =>
      (_db.select(_db.expenses)..where(
            (e) => e.isSynced.equals(false) & e.ownerId.equals(owner),
          ))
          .get();

  Future<List<LeakZoneRow>> _pendingLeakZones(String owner) =>
      (_db.select(_db.leakZones)..where(
            (z) => z.isSynced.equals(false) & z.ownerId.equals(owner),
          ))
          .get();

  Future<bool> _hasPending(String owner) async =>
      (await _pendingCycles(owner)).isNotEmpty ||
      (await _pendingCommitments(owner)).isNotEmpty ||
      (await _pendingExpenses(owner)).isNotEmpty ||
      (await _pendingLeakZones(owner)).isNotEmpty;

  /// Devuelve cuántas filas rechazó el servidor.
  Future<int> _push(String owner) async {
    var rejected = 0;
    rejected += await _pushTable(
      _db.budgetCycles,
      [
        for (final r in await _pendingCycles(owner))
          (r.id, r.updatedAt, SyncMappers.cycleToRemote(r)),
      ],
      owner,
    );
    rejected += await _pushTable(
      _db.cycleCommitments,
      [
        for (final r in await _pendingCommitments(owner))
          (r.id, r.updatedAt, SyncMappers.commitmentToRemote(r)),
      ],
      owner,
    );
    rejected += await _pushTable(
      _db.expenses,
      [
        for (final r in await _pendingExpenses(owner))
          (r.id, r.updatedAt, SyncMappers.expenseToRemote(r)),
      ],
      owner,
    );
    rejected += await _pushTable(
      _db.leakZones,
      [
        for (final r in await _pendingLeakZones(owner))
          (r.id, r.updatedAt, SyncMappers.leakZoneToRemote(r)),
      ],
      owner,
    );
    return rejected;
  }

  Future<int> _pushTable(
    TableInfo<Table, dynamic> table,
    List<(String, DateTime, Map<String, dynamic>)> rows,
    String owner,
  ) async {
    final name = table.actualTableName;
    var rejected = 0;
    for (var i = 0; i < rows.length; i += _batchSize) {
      final chunk = rows.sublist(
        i,
        i + _batchSize > rows.length ? rows.length : i + _batchSize,
      );
      try {
        await _remote.upsert(name, [for (final r in chunk) r.$3]);
        _checkOwner(owner);
        await _markSynced(table, chunk);
      } on SyncRejected catch (e) {
        // Una fila mala no debe frenar a las demás: se suben de a una y las
        // rechazadas quedan pendientes (se avisa en el menú de la cuenta).
        if (chunk.length == 1) {
          debugPrint('SyncWorker: $name ${chunk.first.$1} rechazada: $e');
          rejected++;
          continue;
        }
        for (final row in chunk) {
          try {
            await _remote.upsert(name, [row.$3]);
            _checkOwner(owner);
            await _markSynced(table, [row]);
          } on SyncRejected catch (e) {
            debugPrint('SyncWorker: $name ${row.$1} rechazada: $e');
            rejected++;
          }
        }
      }
    }
    return rejected;
  }

  /// Marca como subidas solo las filas que no cambiaron mientras se subían;
  /// si cambiaron, siguen pendientes y van en la próxima vuelta.
  Future<void> _markSynced(
    TableInfo<Table, dynamic> table,
    List<(String, DateTime, Map<String, dynamic>)> rows,
  ) {
    return _db.transaction(() async {
      for (final (id, updatedAt, _) in rows) {
        await _db.customUpdate(
          'UPDATE ${table.actualTableName} SET is_synced = 1 '
          'WHERE id = ? AND updated_at = ?',
          variables: [Variable<String>(id), Variable<DateTime>(updatedAt)],
          updates: {table},
          updateKind: UpdateKind.update,
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Bajada
  // ---------------------------------------------------------------------------

  Future<void> _pull(String owner) async {
    await _pullTable(owner, 'budget_cycles', (m) async {
      final local = await (_db.select(
        _db.budgetCycles,
      )..where((c) => c.id.equals(m['id'] as String))).getSingleOrNull();
      if (_keepLocal(local?.isSynced, local?.updatedAt, m)) return;
      await _db
          .into(_db.budgetCycles)
          .insertOnConflictUpdate(SyncMappers.cycleFromRemote(m, owner));
    });
    await _pullTable(owner, 'cycle_commitments', (m) async {
      final local = await (_db.select(
        _db.cycleCommitments,
      )..where((c) => c.id.equals(m['id'] as String))).getSingleOrNull();
      if (_keepLocal(local?.isSynced, local?.updatedAt, m)) return;
      await _db
          .into(_db.cycleCommitments)
          .insertOnConflictUpdate(SyncMappers.commitmentFromRemote(m));
    });
    await _pullTable(owner, 'expenses', (m) async {
      final local = await (_db.select(
        _db.expenses,
      )..where((e) => e.id.equals(m['id'] as String))).getSingleOrNull();
      if (_keepLocal(local?.isSynced, local?.updatedAt, m)) return;
      await _db
          .into(_db.expenses)
          .insertOnConflictUpdate(SyncMappers.expenseFromRemote(m, owner));
    });
    await _pullTable(owner, 'leak_zones', (m) async {
      final local = await (_db.select(
        _db.leakZones,
      )..where((z) => z.id.equals(m['id'] as String))).getSingleOrNull();
      if (_keepLocal(local?.isSynced, local?.updatedAt, m)) return;
      await _db
          .into(_db.leakZones)
          .insertOnConflictUpdate(SyncMappers.leakZoneFromRemote(m, owner));
    });
  }

  /// Un cambio local aún sin subir y al menos igual de nuevo que el remoto
  /// gana: se queda y sube en la próxima vuelta.
  static bool _keepLocal(
    bool? localSynced,
    DateTime? localUpdatedAt,
    Map<String, dynamic> remote,
  ) {
    if (localSynced == null || localSynced || localUpdatedAt == null) {
      return false;
    }
    final remoteUpdatedAt = SyncMappers.parseTime(remote['updated_at']);
    return !remoteUpdatedAt.isAfter(localUpdatedAt);
  }

  Future<void> _pullTable(
    String owner,
    String table,
    Future<void> Function(Map<String, dynamic> row) apply,
  ) async {
    final key = cursorKey(owner, table);
    final since = _prefs.getString(key);
    DateTime? newest = since == null ? null : DateTime.parse(since);
    var offset = 0;
    while (true) {
      final page = await _remote.fetchChanges(
        table,
        since: since,
        offset: offset,
        limit: _pageSize,
      );
      _checkOwner(owner);
      await _db.transaction(() async {
        for (final row in page) {
          await apply(row);
          final updatedAt = DateTime.parse(row['updated_at'] as String);
          if (newest == null || updatedAt.isAfter(newest!)) newest = updatedAt;
        }
      });
      if (page.length < _pageSize) break;
      offset += page.length;
    }
    // La marca se guarda al terminar la tabla: el desplazamiento de las
    // páginas depende de [since].
    final mark = newest;
    if (mark != null) await _prefs.setString(key, SyncMappers.utc(mark));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _changes?.cancel();
    _scope.removeListener(_onOwnerChanged);
    super.dispose();
  }
}

class _OwnerChanged implements Exception {
  const _OwnerChanged();
}
