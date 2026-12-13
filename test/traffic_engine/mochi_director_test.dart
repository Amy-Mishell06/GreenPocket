import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/features/traffic_engine/domain/entities/traffic_status.dart';
import 'package:green_pocket/features/traffic_engine/presentation/mochi/mochi_director.dart';

/// Reglas de qué hace Mochi ante cada evento (Fase 3 del plan de animaciones).
void main() {
  late DateTime now;
  late MochiDirector director;

  void wait(int ms) => now = now.add(Duration(milliseconds: ms));

  setUp(() {
    now = DateTime(2026, 12, 13, 10);
    director = MochiDirector(clock: () => now);
  });

  const green = TrafficStatus.green;
  const yellow = TrafficStatus.yellow;
  const red = TrafficStatus.red;
  const coin = MochiPlay(
    MochiReaction.catchCoin,
    delay: MochiDirector.reactionDelay,
  );
  const scare = MochiPlay(
    MochiReaction.startle,
    delay: MochiDirector.reactionDelay,
  );

  group('Gastos', () {
    test('dentro de la cuota atrapa la moneda, con pausa para que se cierre la hoja', () {
      expect(
        director.handle(const ExpenseRegistered('a', brokeMargin: false)),
        coin,
      );
    });

    test('si rompe el margen se asusta', () {
      expect(
        director.handle(const ExpenseRegistered('a', brokeMargin: true)),
        scare,
      );
    });

    test('el cambio de semáforo que trae el gasto no repite la reacción', () {
      director.handle(const ExpenseRegistered('a', brokeMargin: true));
      wait(150);
      expect(director.handle(const StatusChanged(yellow, red)), isNull);
      expect(director.pending, isEmpty);
    });

    test('si el semáforo llega antes que el gasto, manda el gasto', () {
      expect(
        director.handle(const StatusChanged(green, yellow)),
        const MochiPlay(MochiReaction.greet),
      );
      wait(40);
      expect(
        director.handle(const ExpenseRegistered('a', brokeMargin: false)),
        coin,
      );
      expect(director.current, coin);
    });

    test('el susto le gana a la moneda en curso', () {
      director.handle(const ExpenseRegistered('a', brokeMargin: false));
      wait(500);
      expect(
        director.handle(const ExpenseRegistered('b', brokeMargin: true)),
        scare,
      );
    });

    test('una moneda durante un susto espera su turno, ya sin pausa', () {
      director.handle(const ExpenseRegistered('a', brokeMargin: true));
      wait(500);
      expect(
        director.handle(const ExpenseRegistered('b', brokeMargin: false)),
        isNull,
      );
      expect(director.pending, [MochiReaction.catchCoin]);
      wait(800);
      expect(director.finished(), const MochiPlay(MochiReaction.catchCoin));
      expect(director.pending, isEmpty);
    });

    test('lo que espera demasiado caduca', () {
      director.handle(const ExpenseRegistered('a', brokeMargin: true));
      director.handle(const ExpenseRegistered('b', brokeMargin: false));
      wait(MochiDirector.maxWait.inMilliseconds + 1);
      expect(director.finished(), isNull);
    });
  });

  group('Semáforo', () {
    test('pasar a Rojo lo asusta; otros cambios solo lo hacen saludar', () {
      expect(
        director.handle(const StatusChanged(yellow, red)),
        const MochiPlay(MochiReaction.startle),
      );
      director.finished();
      expect(
        director.handle(const StatusChanged(red, yellow)),
        const MochiPlay(MochiReaction.greet),
      );
      director.finished();
      expect(
        director.handle(const StatusChanged(green, yellow)),
        const MochiPlay(MochiReaction.greet),
      );
    });

    test('no se asusta más de una vez cada pocos segundos (slider de ida y vuelta)', () {
      director.handle(const StatusChanged(yellow, red));
      director.finished();
      wait(1500);
      director.handle(const StatusChanged(red, yellow));
      director.finished();
      wait(500);
      expect(
        director.handle(const StatusChanged(yellow, red)),
        const MochiPlay(MochiReaction.greet),
      );
      director.finished();
      wait(MochiDirector.startleCooldown.inMilliseconds);
      director.handle(const StatusChanged(red, yellow));
      director.finished();
      expect(
        director.handle(const StatusChanged(yellow, red)),
        const MochiPlay(MochiReaction.startle),
      );
    });

    test('los cambios seguidos no reinician el saludo ni se acumulan', () {
      director.handle(const StatusChanged(green, yellow));
      wait(100);
      expect(director.handle(const StatusChanged(yellow, green)), isNull);
      expect(director.pending, isEmpty);
    });

    test('sin cambio real no hace nada', () {
      expect(director.handle(const StatusChanged(green, green)), isNull);
    });
  });

  group('Intro y toques', () {
    test('al aparecer se asoma', () {
      expect(
        director.handle(const MochiAppeared()),
        const MochiPlay(MochiReaction.intro),
      );
    });

    test('tocarlo mientras está quieto lo hace saludar', () {
      expect(
        director.handle(const MochiTapped()),
        const MochiPlay(MochiReaction.greet),
      );
    });

    test('tocarlo mientras hace algo no lo interrumpe ni se acumula', () {
      director.handle(const ExpenseRegistered('a', brokeMargin: false));
      expect(director.handle(const MochiTapped()), isNull);
      expect(director.pending, isEmpty);
    });

    test('un gasto interrumpe la intro', () {
      director.handle(const MochiAppeared());
      expect(
        director.handle(const ExpenseRegistered('a', brokeMargin: false)),
        coin,
      );
    });
  });
}
