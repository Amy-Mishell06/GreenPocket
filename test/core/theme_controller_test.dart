import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:green_pocket/core/design_system/app_colors.dart';
import 'package:green_pocket/core/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// C12: tema claro y oscuro.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => AppColors.use(AppPalette.light));

  test('según el teléfono sigue el brillo del sistema', () {
    final c = ThemeController.memory();
    expect(c.isDarkFor(Brightness.dark), isTrue);
    expect(c.isDarkFor(Brightness.light), isFalse);
  });

  test('claro y oscuro ignoran el brillo del sistema', () {
    expect(
      ThemeController.memory(AppThemeChoice.dark).isDarkFor(Brightness.light),
      isTrue,
    );
    expect(
      ThemeController.memory(AppThemeChoice.light).isDarkFor(Brightness.dark),
      isFalse,
    );
  });

  test('cambiar la paleta cambia los colores de AppColors', () {
    final c = ThemeController.memory(AppThemeChoice.dark);
    expect(c.applyPalette(Brightness.light), isTrue);
    expect(AppColors.isDark, isTrue);
    expect(AppColors.surfaceCard, AppPalette.dark.surfaceCard);
    // Aplicar la misma paleta otra vez no obliga a redibujar.
    expect(c.applyPalette(Brightness.light), isFalse);
  });

  test('la elección se guarda y se recuerda', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final first = await ThemeController.load(prefs: prefs);
    expect(first.choice, AppThemeChoice.system);
    await first.choose(AppThemeChoice.dark);

    final again = await ThemeController.load(prefs: prefs);
    expect(again.choice, AppThemeChoice.dark);
  });

  test('en oscuro el texto contrasta con las tarjetas y los fondos de estado', () {
    const p = AppPalette.dark;
    for (final bg in [
      p.backgroundCanvas,
      p.surfaceCard,
      p.statusGreenBg,
      p.statusYellowBg,
      p.statusRedBg,
      p.savingsPurple,
    ]) {
      expect(_contrast(p.inkBorder, bg), greaterThanOrEqualTo(4.5), reason: '$bg');
    }
  });
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}
