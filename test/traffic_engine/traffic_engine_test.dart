import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/budget_cycle.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/compensation_mode.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/calculate_recovery.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/evaluate_traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/domain/usecases/simulate_what_if.dart';

/// Ciclo de prueba: $100 en 10 días (lun 7 dic → mié 16 dic) = $10/día.
BudgetCycle cycle([CompensationMode mode = CompensationMode.soft]) => BudgetCycle(
      id: 'test',
      budget: 100,
      startDate: DateTime(2026, 12, 7),
      endDate: DateTime(2026, 12, 16),
      mode: mode,
    );

void main() {
  const evaluate = EvaluateTrafficStatus();

  group('BudgetCycle', () {
    test('cuenta días y fines de semana', () {
      final c = cycle();
      expect(c.totalDays, 10);
      expect(c.plannedDaily, 10);
      expect(c.daysLeftIncluding(DateTime(2026, 12, 9)), 8);
      expect(c.weekendDaysFrom(DateTime(2026, 12, 10)), 2); // sáb 12 y dom 13
    });

    test('sabe cuándo terminó', () {
      final c = cycle();
      expect(c.hasEndedBy(DateTime(2026, 12, 16, 23, 59)), isFalse); // último día
      expect(c.hasEndedBy(DateTime(2026, 12, 17)), isTrue);
    });
  });

  group('EvaluateTrafficStatus', () {
    test('Verde si se usa menos del 80 % de la cuota', () {
      final s = evaluate(
          cycle: cycle(), spentBeforeToday: 0, spentToday: 5, today: DateTime(2026, 12, 7));
      expect(s.status, TrafficStatus.green);
      expect(s.todayQuota, 10);
      expect(s.availableToday, 5);
    });

    test('Amarillo al pasar el 80 % sin exceder', () {
      final s = evaluate(
          cycle: cycle(), spentBeforeToday: 0, spentToday: 8.5, today: DateTime(2026, 12, 7));
      expect(s.status, TrafficStatus.yellow);
    });

    test('El Ahorro Base absorbe el exceso → Amarillo', () {
      // Día 3: se planificaron $20 y se gastaron $10 → Ahorro Base de $10.
      final s = evaluate(
          cycle: cycle(), spentBeforeToday: 10, spentToday: 15, today: DateTime(2026, 12, 9));
      expect(s.baseSavings, 10);
      expect(s.overToday, 5);
      expect(s.status, TrafficStatus.yellow);
    });

    test('Rojo si el exceso supera el Ahorro Base', () {
      final s = evaluate(
          cycle: cycle(), spentBeforeToday: 10, spentToday: 25, today: DateTime(2026, 12, 9));
      expect(s.status, TrafficStatus.red);
    });

    test('Rojo si se acaba el presupuesto', () {
      final s = evaluate(
          cycle: cycle(), spentBeforeToday: 95, spentToday: 6, today: DateTime(2026, 12, 15));
      expect(s.status, TrafficStatus.red);
    });

    test('Modo Suave reparte el déficit entre los días que quedan', () {
      // Día 3: planificado $20, gastado $30 → déficit $10 / 8 días.
      final s = evaluate(
          cycle: cycle(), spentBeforeToday: 30, spentToday: 0, today: DateTime(2026, 12, 9));
      expect(s.deficit, 10);
      expect(s.todayQuota, closeTo(8.75, 0.001));
    });

    test('Modo Express recupera en 3 días', () {
      final s = evaluate(
          cycle: cycle(CompensationMode.express),
          spentBeforeToday: 30,
          spentToday: 0,
          today: DateTime(2026, 12, 9));
      expect(s.todayQuota, closeTo(10 - 10 / 3, 0.001));
    });

    test('Modo Express salda el déficit completo en 3 días', () {
      // Día 1 (lun 7): gasta $25 → déficit $15. Ventana: 8, 9 y 10 de dic.
      // Si cada día gasta exactamente su cuota, el déficit debe llegar a 0.
      final c = cycle(CompensationMode.express);
      final byDay = <DateTime, double>{BudgetCycle.dateOnly(DateTime(2026, 12, 7)): 25};
      var before = 25.0;

      for (final day in [8, 9, 10]) {
        final today = DateTime(2026, 12, day);
        final s = evaluate(
            cycle: c,
            spentBeforeToday: before,
            spentToday: 0,
            today: today,
            spentByDay: byDay);
        // Recorte fijo de $5/día: no decae cada día.
        expect(s.todayQuota, closeTo(5, 0.001), reason: 'día $day');
        byDay[BudgetCycle.dateOnly(today)] = s.todayQuota;
        before += s.todayQuota;
      }

      final after = evaluate(
          cycle: c,
          spentBeforeToday: before,
          spentToday: 0,
          today: DateTime(2026, 12, 11),
          spentByDay: byDay);
      expect(after.deficit, closeTo(0, 0.001));
      expect(after.todayQuota, closeTo(10, 0.001));
    });

    test('Modo Express pasa a Suave si la ventana venció sin saldar', () {
      // Déficit nace el 8; el 11 la ventana (8–10) ya venció y sigue habiendo
      // $6 de déficit → se reparte entre los 6 días que quedan.
      final c = cycle(CompensationMode.express);
      final byDay = {
        BudgetCycle.dateOnly(DateTime(2026, 12, 7)): 25.0,
        BudgetCycle.dateOnly(DateTime(2026, 12, 8)): 7.0,
        BudgetCycle.dateOnly(DateTime(2026, 12, 9)): 7.0,
        BudgetCycle.dateOnly(DateTime(2026, 12, 10)): 7.0,
      };
      final s = evaluate(
          cycle: c,
          spentBeforeToday: 46,
          spentToday: 0,
          today: DateTime(2026, 12, 11),
          spentByDay: byDay);
      expect(s.deficit, closeTo(6, 0.001));
      expect(s.todayQuota, closeTo(10 - 6 / 6, 0.001));
    });

    test('Modo Fin de semana no recorta entre semana', () {
      final s = evaluate(
          cycle: cycle(CompensationMode.weekend),
          spentBeforeToday: 30,
          spentToday: 0,
          today: DateTime(2026, 12, 9)); // miércoles
      expect(s.todayQuota, 10);
    });

    test('Modo Fin de semana recorta el sábado', () {
      // Sábado 12: planificado $50, gastado $60 → déficit $10 / 2 días de finde.
      final s = evaluate(
          cycle: cycle(CompensationMode.weekend),
          spentBeforeToday: 60,
          spentToday: 0,
          today: DateTime(2026, 12, 12));
      expect(s.todayQuota, closeTo(5, 0.001));
    });
  });

  group('CalculateRecovery', () {
    const recovery = CalculateRecovery();

    test('Sin déficit no hay planes', () {
      final c = cycle();
      final s = evaluate(
          cycle: c, spentBeforeToday: 10, spentToday: 5, today: DateTime(2026, 12, 9));
      expect(recovery(cycle: c, summary: s, today: DateTime(2026, 12, 9)), isEmpty);
    });

    test('Calcula los 3 modos para el déficit de mañana en adelante', () {
      final c = cycle();
      final today = DateTime(2026, 12, 9);
      // Planificado hasta hoy: $30. Gastado: $36 → déficit $6, quedan 7 días.
      final s = evaluate(cycle: c, spentBeforeToday: 20, spentToday: 16, today: today);
      final plans = recovery(cycle: c, summary: s, today: today);

      expect(plans, hasLength(3));
      expect(plans[0].mode, CompensationMode.soft);
      expect(plans[0].dailyCut, closeTo(6 / 7, 0.001));
      expect(plans[1].mode, CompensationMode.express);
      expect(plans[1].dailyCut, closeTo(2, 0.001));
      expect(plans[2].mode, CompensationMode.weekend);
      expect(plans[2].dailyCut, closeTo(3, 0.001));
    });
  });

  group('SimulateWhatIf', () {
    const simulate = SimulateWhatIf();

    test('Detecta el cruce a Amarillo', () {
      final r = simulate(
        cycle: cycle(),
        spentBeforeToday: 0,
        spentToday: 0,
        amount: 9,
        today: DateTime(2026, 12, 7),
      );
      expect(r.before.status, TrafficStatus.green);
      expect(r.after.status, TrafficStatus.yellow);
      expect(r.crosses(TrafficStatus.yellow), isTrue);
      expect(r.crosses(TrafficStatus.red), isFalse);
    });

    test('Detecta el cruce a Rojo y propone compensación', () {
      final r = simulate(
        cycle: cycle(),
        spentBeforeToday: 0,
        spentToday: 0,
        amount: 15,
        today: DateTime(2026, 12, 7),
      );
      expect(r.after.status, TrafficStatus.red);
      expect(r.crosses(TrafficStatus.red), isTrue);
      expect(r.plans, isNotEmpty);
    });
  });
}