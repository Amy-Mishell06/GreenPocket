import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Estilos de texto de GreenPocket.
/// - Space Grotesk (700/800): títulos y cifras.
/// - Inter (500/600): listas y etiquetas.
class AppTextStyles {
  AppTextStyles._();

  /// Números de ancho fijo: evitan que las cifras "salten" al cambiar.
  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  // ---------- Cifras (SIEMPRE tabulares) ----------

  /// Cifra grande del Hero Card ("Disponible seguro hoy").
  static TextStyle get heroAmount => GoogleFonts.spaceGrotesk(
        fontSize: 44,
        fontWeight: FontWeight.w800,
        color: AppColors.inkBorder,
        height: 1.1,
      ).copyWith(fontFeatures: _tabular);

  /// Montos normales: movimientos, resúmenes, valores de un Slider.
  static TextStyle get amount => GoogleFonts.spaceGrotesk(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.inkBorder,
      ).copyWith(fontFeatures: _tabular);

  // ---------- Títulos ----------

  static TextStyle get title => GoogleFonts.spaceGrotesk(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: AppColors.inkBorder,
      );

  static TextStyle get button => GoogleFonts.spaceGrotesk(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: AppColors.inkBorder,
      );

  // ---------- Texto de apoyo ----------

  static TextStyle get body => GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w500,
        color: AppColors.inkBorder,
      );

  static TextStyle get label => GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textMuted,
      );
}