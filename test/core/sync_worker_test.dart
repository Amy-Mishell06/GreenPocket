import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/core/network/sync_mappers.dart';
import 'package:green_pocket/core/network/sync_remote.dart';
import 'package:green_pocket/core/network/sync_worker.dart';
import 'package:green_pocket/core/session/owner_scope.dart';
import 'package:shared_preferences/shared_preferences.dart';

const owner = 'user-a';
const cycleId = '11111111-1111-4111-8111-111111111111';

/// Servidor falso con las mismas reglas que Supabase: upsert por id y el
/// trigger sync_guard (descarta lo más viejo que lo guardado).
class FakeRemote implements ISyncRemote {
  final Map<String, Map<String, Map<String, dynamic>>> rows = {
    for (final t in SyncWorker.tables) t: {},
  };
  final List<String> upsertOrder = [];
  bool offline = false;

  /// Ids que el servidor rechaza (como una restricción CHECK).
  final Set<String> rejectIds = {};

  /// Se llama después de guardar (para simular cambios a mitad de camino).
  Future<void> Function(String table)? afterUpsert;

  @override
  Future<void> upsert(String table, List<Map<String, dynamic>> batch) async {
    if (offline) throw Exception('SocketException: sin internet');
    if (batch.any((r) => rejectIds.contains(r['id']))) {
      throw const SyncRejected('23514 check violation');
    }
    upsertOrder.add(table);
    for (final r in batch) {
      final old = rows[table]![r['id']];
      if (old != null &&
          DateTime.parse(r['updated_at'] as String).isBefore(
            DateTime.parse(old['updated_at'] as String),
          )) {
        continue;
      }
      rows[table]![r['id'] as String] = {...r, 'user_id': owner};
    }
    await afterUpsert?.call(table);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchChanges(
    String table, {
    String? since,
    required int offset,
    required int limit,
  }) async {
    if (offline) throw Exception('SocketException: sin internet');
    final list =
        rows[table]!.values
            .where(
              (r) =>
                  since == null ||
                  DateTime.parse(
                    r['updated_at'] as String,
                  ).isAfter(DateTime.parse(since)),
            )
            .toList()
          ..sort((a, b) {
            final c = DateTime.parse(
              a['updated_at'] as String,
            ).compareTo(DateTime.parse(b['updated_at'] as String));
            return c != 0 ? c : (a['id'] as String).compareTo(b['id'] as String);
          });
    return list.skip(offset).take(limit).toList();
  }
}

void main() {
  late AppDatabase db;
  late FakeRemote remote;
  late OwnerScope scope;
  late SharedPreferences prefs;
  String? session;

  SyncWorker worker({int batchSize = 200, int pageSize = 500}) => SyncWorker(
    db: db,
    remote: remote,
    prefs: prefs,
    scope: scope,
    sessionUserId: () => session,
    batchSize: batchSize,
    pageSize: pageSize,
  );

  final t0 = DateTime.utc(2026, 12, 10, 12);

  Future<void> addCycle({String id = cycleId, String? ownerId = owner}) =>
      db.into(db.budgetCycles).insert(
        BudgetCyclesCompanion.insert(
          id: id,
          budgetCents: 10000,
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 31),
          ownerId: Value(ownerId),
          createdAt: Value(t0),
          updatedAt: Value(t0),
        ),
      );

  Future<void> addExpense(
    String id, {
    int amount = 250,
    String? ownerId = owner,
    DateTime? updatedAt,
    bool synced = false,
  }) => db.into(db.expenses).insert(
    ExpensesCompanion.insert(
      id: id,
      cycleId: cycleId,
      amountCents: amount,
      category: 'food',
      spentAt: DateTime(2026, 12, 10, 8, 30),
      ownerId: Value(ownerId),
      createdAt: Value(t0),
      updatedAt: Value(updatedAt ?? t0),
      isSynced: Value(synced),
    ),
  );

  Future<ExpenseRow> expense(String id) => (db.select(
    db.expenses,
  )..where((e) => e.id.equals(id))).getSingle();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase(NativeDatabase.memory());
    remote = FakeRemote();
    scope = OwnerScope(owner);
    session = owner;
  });

  tearDown(() => db.close());

  group('subida', () {
    test('sube lo pendiente de la cuenta en orden y lo marca', () async {
      await addCycle();
      await db.into(db.cycleCommitments).insert(
        CycleCommitmentsCompanion.insert(
          id: 'c1',
          cycleId: cycleId,
          title: 'Bus',
          amountCents: 35,
          frequency: const Value('weekdays'),
        ),
      );
      await addExpense('e1');
      await db.into(db.leakZones).insert(
        LeakZonesCompanion.insert(
          id: 'z1',
          latitude: -0.18,
          longitude: -78.48,
          lastHitAt: t0,
          ownerId: const Value(owner),
        ),
      );

      final w = worker();
      await w.sync();

      expect(remote.upsertOrder, SyncWorker.tables);
      expect(w.status, SyncStatus.idle);
      expect((await expense('e1')).isSynced, isTrue);
      final c = await db.select(db.budgetCycles).getSingle();
      expect(c.isSynced, isTrue);

      final sent = remote.rows['budget_cycles']![cycleId]!;
      expect(sent['start_date'], '2026-12-01');
      expect(sent['end_date'], '2026-12-31');
      expect(sent['updated_at'], '2026-12-10T12:00:00.000Z');
      expect(sent.containsKey('is_synced'), isFalse);
      expect(sent.containsKey('owner_id'), isFalse);
      expect(remote.rows['cycle_commitments']!['c1']!['frequency'], 'weekdays');
      expect(remote.rows['expenses']!['e1']!['kind'], 'expense');
    });

    test('no sube datos de invitado ni de otra cuenta', () async {
      await addCycle();
      await addCycle(id: '22222222-2222-4222-8222-222222222222', ownerId: null);
      await addExpense('mine');
      await addExpense('guest', ownerId: null);
      await addExpense('other', ownerId: 'user-b');

      await worker().sync();

      expect(remote.rows['budget_cycles']!.keys, [cycleId]);
      expect(remote.rows['expenses']!.keys, ['mine']);
      expect((await expense('guest')).isSynced, isFalse);
      expect((await expense('other')).isSynced, isFalse);
    });

    test('sin sesión en Supabase no hace nada', () async {
      await addCycle();
      session = null;
      final w = worker();
      await w.sync();
      expect(remote.upsertOrder, isEmpty);
      expect(w.status, SyncStatus.idle);
    });

    test('un cambio mientras se subía queda pendiente', () async {
      await addCycle();
      await addExpense('e1');
      remote.afterUpsert = (table) async {
        if (table != 'expenses') return;
        remote.afterUpsert = null;
        await (db.update(db.expenses)..where((e) => e.id.equals('e1'))).write(
          ExpensesCompanion(
            amountCents: const Value(900),
            updatedAt: Value(t0.add(const Duration(minutes: 5))),
            isSynced: const Value(false),
          ),
        );
      };

      await worker().sync();

      final e = await expense('e1');
      expect(e.amountCents, 900);
      expect(e.isSynced, isFalse);
      // La siguiente vuelta lo sube.
      await worker().pushPending();
      expect(remote.rows['expenses']!['e1']!['amount_cents'], 900);
      expect((await expense('e1')).isSynced, isTrue);
    });

    test('una fila rechazada no frena a las demás', () async {
      await addCycle();
      await addExpense('ok1');
      await addExpense('bad');
      await addExpense('ok2');
      remote.rejectIds.add('bad');

      final w = worker();
      await w.sync();

      expect(remote.rows['expenses']!.keys, unorderedEquals(['ok1', 'ok2']));
      expect((await expense('bad')).isSynced, isFalse);
      expect((await expense('ok1')).isSynced, isTrue);
      expect(w.status, SyncStatus.error);
      expect(w.rejectedCount, 1);
    });

    test('sin internet todo queda pendiente', () async {
      await addCycle();
      await addExpense('e1');
      remote.offline = true;

      final w = worker();
      await w.sync();

      expect(w.status, SyncStatus.offline);
      expect((await expense('e1')).isSynced, isFalse);
      expect(w.lastSyncedAt, isNull);

      remote.offline = false;
      await w.sync();
      expect(w.status, SyncStatus.idle);
      expect((await expense('e1')).isSynced, isTrue);
      expect(w.lastSyncedAt, isNotNull);
    });
  });

  group('bajada', () {
    Map<String, dynamic> remoteExpense(
      String id, {
      required DateTime updatedAt,
      int amount = 400,
      DateTime? deletedAt,
    }) => {
      'id': id,
      'user_id': owner,
      'cycle_id': cycleId,
      'amount_cents': amount,
      'category': 'transport',
      'description': 'bus',
      'source': 'voice',
      'kind': 'expense',
      'spent_at': '2026-12-11T13:00:00+00:00',
      'latitude': null,
      'longitude': null,
      'broke_margin': false,
      'created_at': '2026-12-11T13:00:00+00:00',
      'updated_at': SyncMappers.utc(updatedAt),
      'deleted_at': deletedAt == null ? null : SyncMappers.utc(deletedAt),
    };

    void seedRemoteCycle() {
      remote.rows['budget_cycles']![cycleId] = {
        'id': cycleId,
        'user_id': owner,
        'budget_cents': 50000,
        'start_date': '2026-12-01',
        'end_date': '2026-12-15',
        'compensation_mode': 'express',
        'profile': 'student',
        'reserved_cents': 0,
        'leftover_mode': 'nextDays',
        'savings_goal_cents': 2000,
        'is_active': true,
        'created_at': '2026-12-01T05:00:00+00:00',
        'updated_at': '2026-12-01T05:00:00+00:00',
        'deleted_at': null,
      };
    }

    test('baja lo de la cuenta y lo guarda como suyo y subido', () async {
      seedRemoteCycle();
      remote.rows['expenses']!['r1'] = remoteExpense(
        'r1',
        updatedAt: DateTime.utc(2026, 12, 11, 13),
      );

      await worker().sync();

      final c = await db.select(db.budgetCycles).getSingle();
      expect(c.ownerId, owner);
      expect(c.isSynced, isTrue);
      expect(c.startDate, DateTime(2026, 12, 1));
      expect(c.endDate, DateTime(2026, 12, 15));
      expect(c.leftoverMode, 'nextDays');
      expect(c.savingsGoalCents, 2000);
      final e = await expense('r1');
      expect(e.ownerId, owner);
      expect(e.isSynced, isTrue);
      expect(e.spentAt, DateTime.utc(2026, 12, 11, 13).toLocal());
      expect(
        prefs.getString(SyncWorker.cursorKey(owner, 'expenses')),
        '2026-12-11T13:00:00.000Z',
      );
    });

    test('pagina y luego solo pide lo nuevo', () async {
      seedRemoteCycle();
      for (var i = 0; i < 7; i++) {
        remote.rows['expenses']!['r$i'] = remoteExpense(
          'r$i',
          updatedAt: DateTime.utc(2026, 12, 11, 13, i),
        );
      }
      await worker(pageSize: 3).sync();
      expect(await db.select(db.expenses).get(), hasLength(7));

      remote.rows['expenses']!['r3'] = remoteExpense(
        'r3',
        amount: 999,
        updatedAt: DateTime.utc(2026, 12, 12),
      );
      await worker(pageSize: 3).sync();
      expect((await expense('r3')).amountCents, 999);
      expect(
        prefs.getString(SyncWorker.cursorKey(owner, 'expenses')),
        '2026-12-12T00:00:00.000Z',
      );
    });

    test('gana el cambio más reciente', () async {
      seedRemoteCycle();
      await worker().sync(); // baja el ciclo
      // Local sin subir y más nuevo que el remoto: se queda y se sube.
      await addExpense(
        'newer-local',
        amount: 111,
        updatedAt: DateTime.utc(2026, 12, 12),
      );
      remote.rows['expenses']!['newer-local'] = remoteExpense(
        'newer-local',
        amount: 222,
        updatedAt: DateTime.utc(2026, 12, 11),
      );
      // Remoto más nuevo que un local ya subido: se reemplaza.
      await addExpense(
        'newer-remote',
        amount: 333,
        updatedAt: DateTime.utc(2026, 12, 11),
        synced: true,
      );
      remote.rows['expenses']!['newer-remote'] = remoteExpense(
        'newer-remote',
        amount: 444,
        updatedAt: DateTime.utc(2026, 12, 13),
        deletedAt: DateTime.utc(2026, 12, 13),
      );

      await worker().sync();

      expect((await expense('newer-local')).amountCents, 111);
      expect(remote.rows['expenses']!['newer-local']!['amount_cents'], 111);
      final replaced = await expense('newer-remote');
      expect(replaced.amountCents, 444);
      expect(replaced.deletedAt, isNotNull);
    });

    test('las marcas son por cuenta', () async {
      seedRemoteCycle();
      await worker().sync();
      expect(prefs.getString(SyncWorker.cursorKey(owner, 'budget_cycles')),
          isNotNull);
      expect(
        prefs.getString(SyncWorker.cursorKey('user-b', 'budget_cycles')),
        isNull,
      );
    });
  });

  group('disparadores', () {
    test('al iniciar sesión sube lo que era de invitado', () async {
      scope = OwnerScope(null);
      session = null;
      await addCycle(ownerId: null);
      final w = worker()..start();
      await pumpEventQueue();
      expect(remote.upsertOrder, isEmpty);

      // Lo que hace OwnerSession: pasa los datos y luego cambia la cuenta.
      await db.claimGuestData(owner);
      session = owner;
      scope.value = owner;
      await pumpEventQueue();
      await w.sync();

      expect(remote.rows['budget_cycles']!.keys, [cycleId]);
      w.dispose();
    });

    test('un cambio local se sube solo tras unos segundos', () async {
      await addCycle();
      final w = SyncWorker(
        db: db,
        remote: remote,
        prefs: prefs,
        scope: scope,
        sessionUserId: () => session,
        debounce: const Duration(milliseconds: 20),
      )..start();
      await w.sync();
      expect(remote.rows['budget_cycles']!, hasLength(1));

      await addExpense('later');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await w.sync(); // espera la vuelta que haya en curso

      expect(remote.rows['expenses']!.keys, ['later']);
      w.dispose();
    });
  });
}
