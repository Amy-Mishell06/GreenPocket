import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/database/app_database.dart';
import 'package:green_pocket/features/traffic_engine/data/repositories/budget_repository_impl.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/compensation_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/user_profile.dart';

/// Perfiles de usuario (docs/05_PERFILES.md, fase 1).
void main() {
  group('Valores sugeridos', () {
    test('cada perfil propone una de sus propias duraciones', () {
      for (final p in UserProfile.values) {
        expect(p.cycleDays, contains(p.defaultDays), reason: p.name);
      }
    });

    test('Independiente también puede elegir un mes', () {
      expect(UserProfile.freelance.cycleDays, contains(30));
    });

    test('plan recomendado por perfil', () {
      expect(UserProfile.student.defaultMode, CompensationMode.soft);
      expect(UserProfile.professional.defaultMode, CompensationMode.weekend);
      expect(UserProfile.freelance.defaultMode, CompensationMode.express);
    });

    test('Independiente escribe su monto: sin montos rápidos', () {
      expect(UserProfile.freelance.suggestedBudgets, isEmpty);
      expect(UserProfile.student.suggestedBudgets, [45, 75, 100]);
    });

    test('fromKey tolera ciclos sin perfil o con un valor desconocido', () {
      expect(UserProfile.fromKey('student'), UserProfile.student);
      expect(UserProfile.fromKey(null), isNull);
      expect(UserProfile.fromKey('otro'), isNull);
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

    BudgetCycle cycle(String id, UserProfile? profile) => BudgetCycle(
          id: id,
          budget: 75,
          startDate: DateTime(2026, 12, 13),
          endDate: DateTime(2026, 12, 27),
          profile: profile,
        );

    test('el ciclo guarda y devuelve su perfil', () async {
      await repo.startCycle(cycle('a', UserProfile.student));
      final saved = await repo.watchActiveCycle().first;
      expect(saved?.profile, UserProfile.student);
    });

    test('un ciclo sin perfil sigue funcionando', () async {
      await repo.startCycle(cycle('b', null));
      final saved = await repo.watchActiveCycle().first;
      expect(saved?.profile, isNull);
      expect(saved?.budget, 75);
    });

    test('cambiar el plan conserva el perfil', () {
      final c = cycle('c', UserProfile.freelance).copyWith(mode: CompensationMode.soft);
      expect(c.profile, UserProfile.freelance);
    });
  });
}
