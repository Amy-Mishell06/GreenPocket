import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../design_system/app_colors.dart';

/// Tema elegido por el usuario (C12).
enum AppThemeChoice {
  system('Según el teléfono'),
  light('Claro'),
  dark('Oscuro');

  final String label;
  const AppThemeChoice(this.label);

  static AppThemeChoice fromKey(String? key) => values.firstWhere(
    (c) => c.name == key,
    orElse: () => AppThemeChoice.system,
  );
}

/// Guarda la elección del tema y decide qué paleta usar ([AppColors]).
class ThemeController extends ChangeNotifier {
  static const _key = 'theme_choice';

  final SharedPreferences? _prefs;
  AppThemeChoice _choice;

  ThemeController._(this._prefs, this._choice);

  /// Lee la elección guardada. Sin almacenamiento (pruebas) usa [initial].
  static Future<ThemeController> load({
    SharedPreferences? prefs,
    AppThemeChoice initial = AppThemeChoice.system,
  }) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    return ThemeController._(p, AppThemeChoice.fromKey(p.getString(_key)));
  }

  /// Sin guardar nada (pruebas).
  ThemeController.memory([AppThemeChoice choice = AppThemeChoice.system])
    : _prefs = null,
      _choice = choice;

  AppThemeChoice get choice => _choice;

  Future<void> choose(AppThemeChoice choice) async {
    if (choice == _choice) return;
    _choice = choice;
    notifyListeners();
    await _prefs?.setString(_key, choice.name);
  }

  /// true si con [platform] (brillo del teléfono) toca el tema oscuro.
  bool isDarkFor(Brightness platform) => switch (_choice) {
    AppThemeChoice.dark => true,
    AppThemeChoice.light => false,
    AppThemeChoice.system => platform == Brightness.dark,
  };

  /// Activa la paleta que corresponde. Devuelve true si cambió.
  bool applyPalette([Brightness? platform]) {
    final brightness =
        platform ?? SchedulerBinding.instance.platformDispatcher.platformBrightness;
    return AppColors.use(
      isDarkFor(brightness) ? AppPalette.dark : AppPalette.light,
    );
  }
}
