import '../../domain/entities/traffic_status.dart';

/// Lo que puede pasarle a Mochi. El director lo convierte en una reacción.
sealed class MochiEvent {
  const MochiEvent();
}

/// Mochi terminó de cargar y aparece en pantalla.
final class MochiAppeared extends MochiEvent {
  const MochiAppeared();
}

/// El usuario tocó a Mochi.
final class MochiTapped extends MochiEvent {
  const MochiTapped();
}

/// El semáforo cambió (gasto, borrado, deshacer, cambio de día o slider).
final class StatusChanged extends MochiEvent {
  final TrafficStatus from;
  final TrafficStatus to;

  const StatusChanged(this.from, this.to);
}

/// Se registró un gasto. [id] identifica el gasto: el mismo id no se
/// reacciona dos veces.
final class ExpenseRegistered extends MochiEvent {
  final Object id;
  final bool brokeMargin;

  const ExpenseRegistered(this.id, {required this.brokeMargin});
}

/// Reacciones que sabe hacer Mochi, de menor a mayor prioridad.
enum MochiReaction {
  /// Parpadea y se balancea (`idle`).
  greet(0),

  /// Se asoma y luego se balancea dos veces (`peek_in` + `idle` ×2).
  intro(1),

  /// Atrapa una moneda y se la come (`catch_coin`).
  catchCoin(2),

  /// Salta del susto con cara alarmada (`startle`).
  startle(3);

  const MochiReaction(this.priority);

  /// Una reacción de mayor prioridad interrumpe a la que esté en curso.
  final int priority;

  /// Solo las reacciones a gastos esperan turno; saludos e intro se descartan
  /// si Mochi está ocupado (repetirlos después no aporta nada).
  bool get waitsTurn => this == catchCoin || this == startle;
}

/// Orden para el widget: qué reacción jugar y cuánto esperar antes.
final class MochiPlay {
  final MochiReaction reaction;
  final Duration delay;

  const MochiPlay(this.reaction, {this.delay = Duration.zero});

  @override
  bool operator ==(Object other) =>
      other is MochiPlay && other.reaction == reaction && other.delay == delay;

  @override
  int get hashCode => Object.hash(reaction, delay);

  @override
  String toString() =>
      'MochiPlay(${reaction.name}, ${delay.inMilliseconds} ms)';
}

/// Decide qué hace Mochi ante cada evento, sin depender de Flutter (ADR-004).
///
/// Reglas:
///  * Gasto dentro de la cuota → moneda; gasto que rompe el margen → susto.
///    Ambas esperan [reactionDelay] para verse cuando se cierra la hoja.
///  * Un cambio de semáforo justo después de un gasto se ignora: el gasto ya
///    tuvo su reacción ([absorbWindow]). Si el semáforo llegó ANTES que el
///    gasto, la reacción del gasto reemplaza a la del semáforo.
///  * Pasar a Rojo asusta a Mochi, pero como mucho una vez cada
///    [startleCooldown]; si no, y en cualquier otro cambio, solo saluda.
///  * Mayor prioridad interrumpe (el susto le gana a la moneda). Lo mismo que
///    ya está haciendo no se repite. Las reacciones a gastos esperan turno en
///    una cola de [maxQueue], y caducan tras [maxWait].
///
/// Uso: el widget llama a [handle] con cada evento y a [finished] cuando
/// termina una reacción; ambos devuelven lo que hay que jugar ahora (o null).
class MochiDirector {
  static const reactionDelay = Duration(milliseconds: 320);
  static const absorbWindow = Duration(seconds: 2);
  static const startleCooldown = Duration(seconds: 5);
  static const maxWait = Duration(seconds: 3);
  static const maxQueue = 2;

  final DateTime Function() _now;

  MochiDirector({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  MochiPlay? _current;
  DateTime? _currentStartedAt;
  bool _currentFromStatus = false;

  DateTime? _lastExpenseAt;
  DateTime? _lastStartleAt;
  final List<({MochiPlay play, DateTime at})> _queue = [];

  /// Reacción en curso (null si Mochi está quieto).
  MochiPlay? get current => _current;

  /// Reacciones esperando turno, en el orden en que se jugarán.
  List<MochiReaction> get pending => [for (final q in _queue) q.play.reaction];

  MochiPlay? handle(MochiEvent event) {
    final now = _now();
    switch (event) {
      case MochiAppeared():
        return _offer(const MochiPlay(MochiReaction.intro), now);

      case MochiTapped():
        return _offer(const MochiPlay(MochiReaction.greet), now);

      case ExpenseRegistered(:final brokeMargin):
        _lastExpenseAt = now;
        final play = MochiPlay(
          brokeMargin ? MochiReaction.startle : MochiReaction.catchCoin,
          delay: reactionDelay,
        );
        // El semáforo se adelantó al aviso del gasto: manda el gasto.
        if (_currentFromStatus &&
            _within(_currentStartedAt, absorbWindow, now)) {
          return _start(play, now);
        }
        return _offer(play, now);

      case StatusChanged(:final from, :final to):
        if (from == to || _within(_lastExpenseAt, absorbWindow, now)) {
          return null;
        }
        final toRed = to == TrafficStatus.red && to.severity > from.severity;
        final scare = toRed && !_within(_lastStartleAt, startleCooldown, now);
        return _offer(
          MochiPlay(scare ? MochiReaction.startle : MochiReaction.greet),
          now,
          fromStatus: true,
        );
    }
  }

  /// La reacción en curso terminó; devuelve la siguiente en la cola, si hay.
  MochiPlay? finished() {
    _current = null;
    _currentStartedAt = null;
    _currentFromStatus = false;
    final now = _now();
    while (_queue.isNotEmpty) {
      final (:play, :at) = _queue.removeAt(0);
      // Ya esperó su turno: no hace falta la pausa inicial.
      if (now.difference(at) <= maxWait) {
        return _start(MochiPlay(play.reaction), now);
      }
    }
    return null;
  }

  MochiPlay? _offer(MochiPlay play, DateTime now, {bool fromStatus = false}) {
    final current = _current;
    if (current == null || play.reaction.priority > current.reaction.priority) {
      return _start(play, now, fromStatus: fromStatus);
    }
    if (current.reaction == play.reaction || !play.reaction.waitsTurn) {
      return null;
    }
    if (_queue.any((q) => q.play.reaction == play.reaction)) return null;

    _queue
      ..add((play: play, at: now))
      ..sort(
        (a, b) => b.play.reaction.priority.compareTo(a.play.reaction.priority),
      );
    if (_queue.length > maxQueue) _queue.removeLast();
    return null;
  }

  MochiPlay _start(MochiPlay play, DateTime now, {bool fromStatus = false}) {
    _current = play;
    _currentStartedAt = now;
    _currentFromStatus = fromStatus;
    if (play.reaction == MochiReaction.startle) _lastStartleAt = now;
    return play;
  }

  static bool _within(DateTime? since, Duration window, DateTime now) =>
      since != null && now.difference(since) < window;
}
