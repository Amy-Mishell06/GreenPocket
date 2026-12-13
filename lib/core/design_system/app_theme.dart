import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light {
    // Inter como fuente por defecto para todo el texto.
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: GoogleFonts.inter().fontFamily,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.backgroundCanvas,

      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.statusGreenAccent,
      ).copyWith(
        primary: AppColors.inkBorder,
        onPrimary: AppColors.surfaceCard,
        surface: AppColors.surfaceCard,
        onSurface: AppColors.inkBorder,
        outline: AppColors.inkBorder,
      ),

      textTheme: base.textTheme.apply(
        bodyColor: AppColors.inkBorder,
        displayColor: AppColors.inkBorder,
      ),

      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.backgroundCanvas,
        foregroundColor: AppColors.inkBorder,
        elevation: 0,
        scrolledUnderElevation: 0, // sin sombra difusa al hacer scroll
        centerTitle: false,
        titleTextStyle: AppTextStyles.title,
      ),

      // Neo-brutalismo: sin "ondas" de tinta ni brillos.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );
  }
}