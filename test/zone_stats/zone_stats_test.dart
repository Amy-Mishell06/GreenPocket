import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/constants/expense_categories.dart';
import 'package:green_pocket/features/expenses/domain/entities/expense.dart';
import 'package:green_pocket/features/expenses/domain/repositories/i_expense_repository.dart';
import 'package:green_pocket/features/zone_stats/domain/zone_total.dart';
import 'package:green_pocket/features/zone_stats/presentation/zone_share_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A9: agrupar gastos por zona (A9.1) y enviarlos solo con permiso (A9.2).
void main() {
  // Miércoles 16 de diciembre de 2026.
  final today = DateTime(2026, 12, 16, 18);
  var n = 0;

  Expense move(
    DateTime at,
    double amount, {
    double? lat = -0.1834,
    double? lng = -78.4812,
    ExpenseCategory category = ExpenseCategory.food,
    ExpenseKind kind = ExpenseKind.expense,
  }) => Expense(
    id: 'e${n++}',
    cycleId: 'c',
    amount: amount,
    category: category,
    description: 'secreto',
    source: ExpenseSource.manual,
    spentAt: at,
    latitude: lat,
    longitude: lng,
    kind: kind,
  );

  group('Agrupar por zona (A9.1)', () {
    const build = BuildZoneTotals();

    test('junta los gastos de la misma zona, semana y categoría', () {
      final totals = build([
        move(DateTime(2026, 12, 14, 9), 2.5),
        // A unos metros: misma zona de ~1 km.
        move(DateTime(2026, 12, 15, 13), 4, lat: -0.1811, lng: -78.4799),
        move(DateTime(2026, 12, 15), 1.25, category: ExpenseCategory.transport),
      ], today: today);

      expect(totals, hasLength(2));
      final food = totals.firstWhere((t) => t.category == 'food');
      expect(food.zoneLat, -0.18);
      expect(food.zoneLng, -78.48);
      expect(food.weekStart, DateTime(2026, 12, 14));
      expect(food.amountCents, 650);
      expect(food.expenseCount, 2);
    });

    test('separa semanas y zonas distintas', () {
      final totals = build([
        move(DateTime(2026, 12, 14), 3),
        move(DateTime(2026, 12, 13), 3), // domingo: semana anterior
        move(DateTime(2026, 12, 14), 3, lat: -0.2100), // otra zona
      ], today: today);
      expect(totals, hasLength(3));
    });

    test('no envía ingresos, gastos sin ubicación ni semanas viejas', () {
      final totals = build([
        move(DateTime(2026, 12, 15), 50, kind: ExpenseKind.income),
        move(DateTime(2026, 12, 15), 3, lat: null, lng: null),
        move(DateTime(2026, 10, 1), 3), // más de 8 semanas atrás
        move(DateTime(2026, 12, 17), 3), // futuro
      ], today: today);
      expect(totals, isEmpty);
    });

    test('el formato es el que espera Supabase, sin datos personales', () {
      final json = build([move(DateTime(2026, 12, 15), 2.5)], today: today)
          .single
          .toJson();
      expect(json, {
        'zone_lat': -0.18,
        'zone_lng': -78.48,
        'week_start': '2026-12-14',
        'category': 'food',
        'amount_cents': 250,
        'expense_count': 1,
      });
      expect(json.values, isNot(contains('secreto')));
    });
  });

  group('Permiso y envío (A9.2)', () {
    late _FakeSender sender;
    late SharedPreferences prefs;
    var signedIn = true;
    var now = today;

    ZoneShareProvider provider() => ZoneShareProvider(
      expenseRepository: _FakeExpenses([move(DateTime(2026, 12, 15), 4)]),
      sender: sender,
      isSignedIn: () => signedIn,
      prefs: prefs,
      clock: () => now,
    );

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      sender = _FakeSender();
      signedIn = true;
      now = today;
    });

    test('sin permiso no envía nada', () async {
      final p = provider();
      expect(p.consent, isFalse);
      expect(await p.syncIfDue(), 0);
      expect(sender.calls, 0);
    });

    test('al aceptar envía en ese momento y lo recuerda', () async {
      final p = provider();
      await p.setConsent(true);
      expect(sender.calls, 1);
      expect(sender.last.single.amountCents, 400);
      expect(p.lastSent, today);
      expect(provider().consent, isTrue);
    });

    test('envía como mucho una vez al día', () async {
      final p = provider();
      await p.setConsent(true);
      now = today.add(const Duration(hours: 3));
      await p.syncIfDue();
      expect(sender.calls, 1);
      now = today.add(const Duration(hours: 25));
      await p.syncIfDue();
      expect(sender.calls, 2);
    });

    test('sin sesión no envía aunque haya permiso', () async {
      await prefs.setBool('zone_share_consent', true);
      signedIn = false;
      expect(await provider().syncIfDue(force: true), 0);
      expect(sender.calls, 0);
    });

    test('sin internet avisa y vuelve a intentar después', () async {
      sender.fail = true;
      final p = provider();
      await p.setConsent(true);
      expect(p.failed, isTrue);
      expect(p.lastSent, isNull);

      sender.fail = false;
      await p.syncIfDue();
      expect(p.failed, isFalse);
      expect(sender.calls, 2);
    });

    test('al desactivar deja de enviar', () async {
      final p = provider();
      await p.setConsent(true);
      await p.setConsent(false);
      now = today.add(const Duration(days: 2));
      await p.syncIfDue();
      expect(sender.calls, 1);
    });
  });
}

class _FakeSender implements IZoneStatsSender {
  int calls = 0;
  bool fail = false;
  List<ZoneTotal> last = const [];

  @override
  Future<int> submit(List<ZoneTotal> totals) async {
    calls++;
    if (fail) throw Exception('sin internet');
    last = totals;
    return totals.length;
  }
}

class _FakeExpenses implements IExpenseRepository {
  final List<Expense> items;
  _FakeExpenses(this.items);

  @override
  Stream<List<Expense>> watchSince(DateTime since) => Stream.value(items);

  @override
  Stream<List<Expense>> watchExpenses(String cycleId) => Stream.value(items);

  @override
  Future<void> addExpense(Expense expense) async {}

  @override
  Future<void> deleteExpense(String id) async {}

  @override
  Future<void> restoreExpense(String id) async {}

  @override
  Future<List<Expense>> getMarginBreakersWithLocation({DateTime? since}) async =>
      const [];
}
