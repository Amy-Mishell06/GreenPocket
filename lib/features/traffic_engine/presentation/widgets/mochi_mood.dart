import '../../domain/entities/traffic_status.dart';

/// Estados de ánimo de Mochi, ligados al semáforo (ADR-004).
/// Cada uno corresponde a una cara del archivo Lottie (ver `MochiRig`).
enum MochiMood {
  happy('¡Vas excelente! Sigue así.'),
  worried('Ojo, ya casi llegas al límite de hoy.'),
  alarmed('¡Te pasaste! Revisemos cómo compensar.');

  const MochiMood(this.phrase);
  final String phrase;

  static MochiMood fromStatus(TrafficStatus s) => switch (s) {
        TrafficStatus.green => MochiMood.happy,
        TrafficStatus.yellow => MochiMood.worried,
        TrafficStatus.red => MochiMood.alarmed,
      };
}
