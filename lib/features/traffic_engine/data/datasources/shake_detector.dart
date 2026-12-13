import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

import '../../../../core/constants/traffic_thresholds.dart';

/// Detecta cuando el usuario agita el teléfono (Innovación 1).
/// Usa el acelerómetro sin gravedad (`userAccelerometerEventStream`).
class ShakeDetector {
  StreamSubscription<UserAccelerometerEvent>? _sub;
  final _shakes = StreamController<void>.broadcast();

  final List<DateTime> _peaks = [];
  DateTime _lastShake = DateTime.fromMillisecondsSinceEpoch(0);

  /// Emite un evento cada vez que se detecta una sacudida.
  Stream<void> get onShake => _shakes.stream;

  void start() {
    _sub ??= userAccelerometerEventStream(
      samplingPeriod: SensorInterval.gameInterval,
    ).listen(
      _onEvent,
      // En escritorio/web puede no haber acelerómetro: se ignora.
      onError: (_) {},
      cancelOnError: true,
    );
  }

  void _onEvent(UserAccelerometerEvent e) {
    final magnitude = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
    if (magnitude < TrafficThresholds.shakeThreshold) return;

    final now = DateTime.now();
    if (now.difference(_lastShake) < TrafficThresholds.shakeCooldown) return;

    _peaks
      ..add(now)
      ..removeWhere(
          (t) => now.difference(t) > TrafficThresholds.shakeWindow);

    if (_peaks.length >= TrafficThresholds.shakeMinCount) {
      _peaks.clear();
      _lastShake = now;
      _shakes.add(null);
    }
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  void dispose() {
    stop();
    _shakes.close();
  }
}