import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

class AppTheme {
  AppTheme._();

  /// Tema de la paleta activa (claro u oscuro, ver [AppColors.use]).
  static ThemeData get current {
    final brightness = AppColors.isDark ? Brightness.dark : Brightness.light;
    // Inter como fuente por defecto para todo el texto.
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: GoogleFonts.inter().fontFamily,
    );

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.backgroundCanvas,

      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.statusGreenAccent,
        brightness: brightness,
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
        // Íconos de la barra de estado legibles sobre el fondo.
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),

      // Selector de fechas y diálogos con la paleta activa.
      dialogTheme: DialogThemeData(backgroundColor: AppColors.backgroundCanvas),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.backgroundCanvas,
      ),
      popupMenuTheme: PopupMenuThemeData(color: AppColors.surfaceCard),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.backgroundCanvas,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.inkBorder,
        contentTextStyle: AppTextStyles.body.copyWith(
          color: AppColors.backgroundCanvas,
        ),
      ),

      // Neo-brutalismo: sin "ondas" de tinta ni brillos.
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
    );
  }
}