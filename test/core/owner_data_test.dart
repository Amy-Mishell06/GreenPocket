import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/features/traffic_engine/data/models/cycle_model.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';

/// A8.1: cada fila sabe de qué cuenta es y cada cuenta ve solo lo suyo.
void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase(NativeDatabase.memory()));
  tearDown(() => db.close());

  BudgetCyclesCompanion cycleFor(String id, String? owner) => BudgetCycle(
        id: id,
        budget: 100,
        startDate: DateTime(2026, 12, 14),
        endDate: DateTime(2026, 12, 20),
      ).toCompanion().copyWith(ownerId: Value(owner));

  test('la base está en la versión 5', () {
    expect(db.schemaVersion, greaterThanOrEqualTo(5));
  });

  test('cada cuenta ve solo su ciclo activo', () async {
    await db.cyclesDao.startNewCycle(cycleFor('ana', 'u-ana'), const [], 'u-ana');
    await db.cyclesDao.startNewCycle(cycleFor('beto', 'u-beto'), const [], 'u-beto');

    expect((await db.cyclesDao.watchActiveCycle(ownerId: 'u-ana').first)?.id, 'ana');
    expect((await db.cyclesDao.watchActiveCycle(ownerId: 'u-beto').first)?.id, 'beto');
    expect(await db.cyclesDao.watchActiveCycle().first, isNull); // invitado
  });

  test('empezar un ciclo no desactiva el de otra cuenta', () async {
    await db.cyclesDao.startNewCycle(cycleFor('ana', 'u-ana'), const [], 'u-ana');
    await db.cyclesDao.startNewCycle(cycleFor('beto', 'u-beto'), const [], 'u-beto');

    final ana = await db.cyclesDao.watchActiveCycle(ownerId: 'u-ana').first;
    expect(ana?.isActive, isTrue);
  });

  test('al iniciar sesión, los datos sin cuenta pasan a esa cuenta', () async {
    await db.cyclesDao.startNewCycle(cycleFor('invitado', null));

    await db.claimGuestData('u-ana');

    expect(await db.cyclesDao.watchActiveCycle().first, isNull);
    expect(
      (await db.cyclesDao.watchActiveCycle(ownerId: 'u-ana').first)?.id,
      'invitado',
    );
  });

  test('reclamar no toca los datos que ya tienen dueño', () async {
    await db.cyclesDao.startNewCycle(cycleFor('beto', 'u-beto'), const [], 'u-beto');

    await db.claimGuestData('u-ana');

    expect(await db.cyclesDao.watchActiveCycle(ownerId: 'u-ana').first, isNull);
    expect(
      (await db.cyclesDao.watchActiveCycle(ownerId: 'u-beto').first)?.id,
      'beto',
    );
  });
}