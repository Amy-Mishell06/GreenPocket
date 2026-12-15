import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/commitment.dart';

/// v8: un teléfono con OTRA versión 7 (la de A7.2 que no se subió: solo la
/// meta de ahorro) debe quedar con las columnas de frecuencia al actualizar.
void main() {
  late List<String> currentSchema;

  setUpAll(() async {
    final fresh = AppDatabase(NativeDatabase.memory());
    final rows = await fresh
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE sql IS NOT NULL "
          "AND name NOT LIKE 'sqlite_%'",
        )
        .get();
    currentSchema = [for (final r in rows) r.read<String>('sql')];
    await fresh.close();
  });

  /// Base que ya está en [version] con el esquema actual menos [without]
  /// (columnas "tabla.columna"). Trae un compromiso diario viejo.
  AppDatabase oldPhone(int version, {List<String> without = const []}) {
    return AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          for (var sql in currentSchema) {
            for (final col in without) {
              final [table, name] = col.split('.');
              if (!sql.contains('"$table"')) continue;
              sql = sql.replaceAll(RegExp('"$name"[^,]*,\\s*'), '');
            }
            raw.execute(sql);
          }
          raw.execute(
            "INSERT INTO budget_cycles (id, budget_cents, start_date, end_date) "
            "VALUES ('c', 10000, 1797206400, 1798416000)",
          );
          raw.execute(
            "INSERT INTO cycle_commitments (id, cycle_id, title, amount_cents, is_daily) "
            "VALUES ('b', 'c', 'Pasaje', 125, 1)",
          );
          // Una versión 7 que ya tenía la frecuencia marcó los diarios.
          if (!without.contains('cycle_commitments.frequency')) {
            raw.execute(
              "UPDATE cycle_commitments SET frequency = 'daily' WHERE is_daily = 1",
            );
          }
          raw.execute('PRAGMA user_version = $version');
        },
      ),
    );
  }

  Future<void> expectRepaired(AppDatabase db) async {
    final repo = BudgetRepositoryImpl(db.cyclesDao);
    final list = await repo.watchCommitments('c').first;
    expect(list.single.frequency, CommitmentFrequency.daily);
    expect(list.single.timesPerWeek, 3);
    // La meta de ahorro se guarda y se lee.
    await repo.startCycle(
      BudgetCycle(
        id: 'n',
        budget: 100,
        startDate: DateTime(2026, 12, 14),
        endDate: DateTime(2026, 12, 20),
        savingsGoal: 20,
      ),
    );
    expect((await repo.watchActiveCycle().first)?.savingsGoal, 20);
    await db.close();
  }

  test('la versión 7 de A7.2 (solo meta) recibe las columnas de frecuencia', () async {
    await expectRepaired(
      oldPhone(
        7,
        without: [
          'cycle_commitments.frequency',
          'cycle_commitments.times_per_week',
        ],
      ),
    );
  });

  test('una versión 7 sin la meta de ahorro la recibe', () async {
    await expectRepaired(
      oldPhone(7, without: ['budget_cycles.savings_goal_cents']),
    );
  });

  test('la versión 7 completa no duplica columnas', () async {
    await expectRepaired(oldPhone(7));
  });

  test('desde la versión 6 llegan todas', () async {
    await expectRepaired(
      oldPhone(
        6,
        without: [
          'cycle_commitments.frequency',
          'cycle_commitments.times_per_week',
          'budget_cycles.savings_goal_cents',
        ],
      ),
    );
  });

  test('el esquema va en la versión 8', () {
    final db = AppDatabase(NativeDatabase.memory());
    expect(db.schemaVersion, 8);
    db.close();
  });
}
