import 'package:material_ui/material_ui.dart';

/// Paleta semántica de GreenPocket (Soft Neo-Brutalism).
/// Regla: nunca escribir Color(0x...) dentro de un widget; usar siempre AppColors.
///
/// Tema claro y oscuro (C12): los colores se leen de la paleta activa, que
/// cambia [ThemeController]. Por eso no son `const`.
class AppColors {
  AppColors._(); // Evita que alguien cree instancias de esta clase.

  static AppPalette _p = AppPalette.light;

  /// true si está activa la paleta oscura.
  static bool get isDark => identical(_p, AppPalette.dark);

  /// Cambia la paleta. Devuelve true si cambió (hay que redibujar todo).
  static bool use(AppPalette palette) {
    if (identical(_p, palette)) return false;
    _p = palette;
    return true;
  }

  // Base
  static Color get backgroundCanvas => _p.backgroundCanvas;
  static Color get surfaceCard => _p.surfaceCard;
  static Color get inkBorder => _p.inkBorder;
  static Color get textMuted => _p.textMuted;

  // Estado Verde
  static Color get statusGreenBg => _p.statusGreenBg;
  static Color get statusGreenAccent => _p.statusGreenAccent;

  // Estado Amarillo
  static Color get statusYellowBg => _p.statusYellowBg;
  static Color get statusYellowAccent => _p.statusYellowAccent;

  // Estado Rojo
  static Color get statusRedBg => _p.statusRedBg;
  static Color get statusRedAccent => _p.statusRedAccent;

  // Ahorro Base (rollover visible)
  static Color get savingsPurple => _p.savingsPurple;

  // Gráficos de estadísticas (C11): un solo tono para magnitudes, aparte de
  // los colores del semáforo, que quedan reservados para el estado.
  static Color get chartBar => _p.chartBar;
  static Color get chartBarMuted => _p.chartBarMuted;
}

/// Juego de colores de un tema. En el oscuro, la tinta (texto, bordes y
/// sombra sólida) es clara y los fondos de estado son oscuros, para que el
/// texto siempre se lea sobre ellos.
class AppPalette {
  final Color backgroundCanvas;
  final Color surfaceCard;
  final Color inkBorder;
  final Color textMuted;
  final Color statusGreenBg;
  final Color statusGreenAccent;
  final Color statusYellowBg;
  final Color statusYellowAccent;
  final Color statusRedBg;
  final Color statusRedAccent;
  final Color savingsPurple;
  final Color chartBar;
  final Color chartBarMuted;

  const AppPalette({
    required this.backgroundCanvas,
    required this.surfaceCard,
    required this.inkBorder,
    required this.textMuted,
    required this.statusGreenBg,
    required this.statusGreenAccent,
    required this.statusYellowBg,
    required this.statusYellowAccent,
    required this.statusRedBg,
    required this.statusRedAccent,
    required this.savingsPurple,
    required this.chartBar,
    required this.chartBarMuted,
  });

  static const light = AppPalette(
    backgroundCanvas: Color(0xFFFAF9F6),
    surfaceCard: Color(0xFFFFFFFF),
    inkBorder: Color(0xFF18181B),
    textMuted: Color(0xFF52525B),
    statusGreenBg: Color(0xFFA7F3D0),
    statusGreenAccent: Color(0xFF10B981),
    statusYellowBg: Color(0xFFFDE68A),
    statusYellowAccent: Color(0xFFF59E0B),
    statusRedBg: Color(0xFFFECACA),
    statusRedAccent: Color(0xFFEF4444),
    savingsPurple: Color(0xFFDDD6FE),
    chartBar: Color(0xFF93C5FD),
    chartBarMuted: Color(0xFFDBEAFE),
  );

  static const dark = AppPalette(
    backgroundCanvas: Color(0xFF121214),
    surfaceCard: Color(0xFF1E1E22),
    inkBorder: Color(0xFFF4F4F5),
    textMuted: Color(0xFFA1A1AA),
    statusGreenBg: Color(0xFF064E3B),
    statusGreenAccent: Color(0xFF34D399),
    statusYellowBg: Color(0xFF713F12),
    statusYellowAccent: Color(0xFFFBBF24),
    statusRedBg: Color(0xFF7F1D1D),
    statusRedAccent: Color(0xFFF87171),
    savingsPurple: Color(0xFF3B2A6B),
    chartBar: Color(0xFF2563EB),
    chartBarMuted: Color(0xFF1E3A5F),
  );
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