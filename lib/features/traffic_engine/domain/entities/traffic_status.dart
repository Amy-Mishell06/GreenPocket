/// Estado del semáforo financiero.
enum TrafficStatus {
  green('Verde'),
  yellow('Amarillo'),
  red('Rojo');

  const TrafficStatus(this.label);
  final String label;

  /// Gravedad para comparar estados (verde < amarillo < rojo).
  int get severity => index;
}