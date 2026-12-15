import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/commitment.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/user_profile.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/evaluate_traffic_status.dart';

/// Compromisos fijos (docs/05_PERFILES.md, fase 2).
void main() {
  const spotify = Commitment(
    id: 's',
    title: 'Spotify',
    amount: 3.5,
    iconKey: 'spotify',
  );
  const bus = Commitment(
    id: 'b',
    title: 'Pasaje',
    amount: 1.25,
    frequency: CommitmentFrequency.daily,
    iconKey: 'bus',
  );

  group('Monto apartado', () {
    test('uno mensual se aparta una vez', () {
      expect(spotify.totalFor(15), 3.5);
    });

    test('uno diario se multiplica por los días del ciclo', () {
      expect(bus.totalFor(15), closeTo(18.75, 1e-9));
      expect(bus.totalFor(7), closeTo(8.75, 1e-9));
    });
  });

  group('Reconocer un gasto que ya está apartado', () {
    test('por palabra clave del sugerido, sin importar mayúsculas', () {
      expect(spotify.matches('SPOTIFY premium'), isTrue);
      expect(bus.matches('pasaje del trole'), isTrue);
      expect(bus.matches('Ecovía'), isTrue);
    });

    test('ChatGPT reconoce otros asistentes', () {
      final ai = Commitment(
        id: 'a',
        title: CommitmentPreset.ai.title,
        amount: 20,
        iconKey: CommitmentPreset.ai.key,
      );
      expect(ai.matches('suscripción a Claude'), isTrue);
      expect(ai.matches('copias'), isFalse);
    });

    test('uno propio usa la primera palabra de su título', () {
      const own = Commitment(id: 'o', title: 'Arriendo cuarto', amount: 120);
      expect(own.matches('pago arriendo'), isTrue);
      expect(own.matches('cuarto'), isFalse);
    });

    test('texto vacío no coincide', () {
      expect(spotify.matches('   '), isFalse);
    });
  });

  group('Sugerencias por perfil', () {
    test('cada perfil tiene sugerencias y todas tienen ícono conocido', () {
      for (final p in UserProfile.values) {
        final presets = CommitmentPreset.forProfile(p);
        expect(presets, isNotEmpty, reason: p.name);
        for (final preset in presets) {
          expect(CommitmentPreset.byKey(preset.key), same(preset));
        }
      }
    });

    test('las claves no se repiten', () {
      final keys = CommitmentPreset.all.map((p) => p.key).toList();
      expect(keys.toSet().length, keys.length);
    });
  });

  group('Cuota diaria con compromisos', () {
    final cycle = BudgetCycle(
      id: 'c',
      budget: 100,
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 10),
      reserved: 40,
    );

    test('solo se reparte lo que queda después de apartar', () {
      expect(cycle.spendable, 60);
      expect(cycle.plannedDaily, 6);
    });

    test('lo apartado nunca deja un saldo negativo', () {
      final tight = BudgetCycle(
        id: 't',
        budget: 30,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 10),
        reserved: 40,
      );
      expect(tight.spendable, 0);
    });

    test('el semáforo compara contra lo que se puede gastar', () {
      const evaluate = EvaluateTrafficStatus();
      final s = evaluate(
        cycle: cycle,
        spentBeforeToday: 55,
        spentToday: 10,
        today: DateTime(2026, 12, 10),
      );
      // 65 gastados: dentro de los 100, pero más que los 60 disponibles.
      expect(s.budget, 60);
      expect(s.status, TrafficStatus.red);
    });
  });

  group('Persistencia', () {
    late AppDatabase db;
    late BudgetRepositoryImpl repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = BudgetRepositoryImpl(db.cyclesDao);
    });
    tearDown(() => db.close());

    test('el ciclo y sus compromisos se guardan juntos', () async {
      final cycle = BudgetCycle(
        id: 'p',
        budget: 75,
        startDate: DateTime(2026, 12, 13),
        endDate: DateTime(2026, 12, 27),
        profile: UserProfile.student,
        reserved: spotify.amount + bus.totalFor(15),
      );
      await repo.startCycle(cycle, commitments: const [spotify, bus]);

      final saved = await repo.watchActiveCycle().first;
      expect(saved?.reserved, closeTo(22.25, 0.001));

      final list = await repo.watchCommitments('p').first;
      // Ordenados de mayor a menor monto.
      expect(list.map((c) => c.title), ['Spotify', 'Pasaje']);
      final savedBus = list.last;
      expect(savedBus.isDaily, isTrue);
      expect(savedBus.amount, closeTo(1.25, 0.001));
      expect(savedBus.iconKey, 'bus');
    });

    test('los compromisos de otro ciclo no se mezclan', () async {
      await repo.startCycle(
        BudgetCycle(
          id: 'x',
          budget: 50,
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 7),
        ),
        commitments: const [spotify],
      );
      expect(await repo.watchCommitments('otro').first, isEmpty);
    });

    test('la tabla de compromisos existe en el esquema actual', () async {
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type='table' AND name='cycle_commitments'",
          )
          .get();
      expect(rows, hasLength(1));
      // v3 creó la tabla de compromisos; versiones posteriores la conservan.
      expect(db.schemaVersion, greaterThanOrEqualTo(3));
    });
  });
}
