import 'package:material_ui/material_ui.dart';

/// Paleta semántica de GreenPocket (Soft Neo-Brutalism).
/// Regla: nunca escribir Color(0x...) dentro de un widget; usar siempre AppColors.
class AppColors {
  AppColors._(); // Evita que alguien cree instancias de esta clase.

  // Base
  static const Color backgroundCanvas = Color(0xFFFAF9F6);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color inkBorder = Color(0xFF18181B);
  static const Color textMuted = Color(0xFF52525B);

  // Estado Verde
  static const Color statusGreenBg = Color(0xFFA7F3D0);
  static const Color statusGreenAccent = Color(0xFF10B981);

  // Estado Amarillo
  static const Color statusYellowBg = Color(0xFFFDE68A);
  static const Color statusYellowAccent = Color(0xFFF59E0B);

  // Estado Rojo
  static const Color statusRedBg = Color(0xFFFECACA);
  static const Color statusRedAccent = Color(0xFFEF4444);

  // Ahorro Base (rollover visible)
  static const Color savingsPurple = Color(0xFFDDD6FE);
}

/// Los 3 estados del semáforo financiero.
enum FinancialStatus { green, yellow, red }

/// Le da a cada estado su color de fondo y su acento,
/// para no repetir "if verde... si no amarillo..." en cada pantalla.
extension FinancialStatusColors on FinancialStatus {
  Color get background => switch (this) {
        FinancialStatus.green => AppColors.statusGreenBg,
        FinancialStatus.yellow => AppColors.statusYellowBg,
        FinancialStatus.red => AppColors.statusRedBg,
      };

  Color get accent => switch (this) {
        FinancialStatus.green => AppColors.statusGreenAccent,
        FinancialStatus.yellow => AppColors.statusYellowAccent,
        FinancialStatus.red => AppColors.statusRedAccent,
      };

  String get label => switch (this) {
        FinancialStatus.green => 'Verde',
        FinancialStatus.yellow => 'Amarillo',
        FinancialStatus.red => 'Rojo',
      };
}