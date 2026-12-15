import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/core/session/owner_scope.dart';
import 'package:green_pocket/core/session/owner_session.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';

/// A8.2: la app muestra solo los datos de la cuenta con sesión.
Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  group('OwnerScope', () {
    test('rehace el stream cuando cambia la cuenta', () async {
      final scope = OwnerScope();
      final seen = <String>[];
      final sub = scope
          .watch((owner) => Stream.value(owner ?? 'invitado'))
          .listen(seen.add);

      await settle();
      scope.value = 'ana';
      await settle();

      expect(seen, ['invitado', 'ana']);
      await sub.cancel();
    });
  });

  group('OwnerSession', () {
    test('al iniciar sesión reclama los datos sin cuenta y cambia de cuenta', () async {
      final scope = OwnerScope();
      final claimed = <String>[];
      final changes = StreamController<String?>();
      final session = OwnerSession(
        scope: scope,
        claimGuestData: (id) async => claimed.add(id),
      );

      await session.start(initial: null, changes: changes.stream);
      expect(scope.ownerId, isNull);

      changes.add('ana');
      await settle();
      expect(claimed, ['ana']);
      expect(scope.ownerId, 'ana');

      changes.add(null); // cerró sesión
      await settle();
      expect(scope.ownerId, isNull);

      await session.dispose();
      await changes.close();
    });

    test('si ya había sesión al abrir la app, reclama al empezar', () async {
      final scope = OwnerScope();
      final claimed = <String>[];
      await OwnerSession(
        scope: scope,
        claimGuestData: (id) async => claimed.add(id),
      ).start(initial: 'ana', changes: const Stream<String?>.empty());

      expect(claimed, ['ana']);
      expect(scope.ownerId, 'ana');
    });
  });

  test('con otra cuenta no se ve el ciclo de la anterior', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final scope = OwnerScope('u-ana');
    final repo = BudgetRepositoryImpl(db.cyclesDao, scope: scope);

    await repo.startCycle(BudgetCycle(
      id: 'ciclo-ana',
      budget: 100,
      startDate: DateTime(2026, 12, 14),
      endDate: DateTime(2026, 12, 20),
    ));

    final seen = <String?>[];
    final sub = repo.watchActiveCycle().listen((c) => seen.add(c?.id));
    await settle();

    scope.value = 'u-beto'; // Beto inicia sesión en el mismo teléfono
    await settle();
    scope.value = 'u-ana'; // vuelve Ana
    await settle();

    expect(seen, ['ciclo-ana', null, 'ciclo-ana']);
    await sub.cancel();
    await db.close();
  });
}