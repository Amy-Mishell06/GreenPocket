/// Umbrales del semáforo financiero y de las innovaciones.
/// Dart puro: lo usan el dominio y la presentación por igual.
class TrafficThresholds {
  TrafficThresholds._();

  /// Si lo gastado hoy supera este porcentaje de la cuota diaria,
  /// el semáforo pasa de Verde a Amarillo (aunque aún no se exceda).
  static const double yellowUsageRatio = 0.8;

  /// Días que usa el Modo Express para recuperar el déficit (48–72 h).
  static const int expressRecoveryDays = 3;

  /// Radio (en metros) para agrupar gastos en una misma Zona de Fuga.
  static const double leakZoneRadiusMeters = 100;

  /// Cantidad de gastos que rompen el margen dentro del mismo radio
  /// para marcar la ubicación como Zona de Fuga.
  static const int leakZoneMinHits = 3;

  /// Una Zona de Fuga caduca si pasan estos días sin gastos que rompan el
  /// margen ahí. Además, cada ciclo nuevo empieza sin zonas activas (A2).
  static const Duration leakZoneMaxAge = Duration(days: 30);

  /// Aceleración (m/s², sin gravedad) que cuenta como una "sacudida".
  static const double shakeThreshold = 13;

  /// Sacudidas necesarias dentro de [shakeWindow] para abrir el What-if.
  static const int shakeMinCount = 2;
  static const Duration shakeWindow = Duration(milliseconds: 800);
  static const Duration shakeCooldown = Duration(seconds: 2);
}