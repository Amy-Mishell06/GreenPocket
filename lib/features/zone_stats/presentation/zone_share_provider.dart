import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../expenses/domain/repositories/i_expense_repository.dart';
import '../domain/zone_total.dart';

/// Permiso y envío de las estadísticas anónimas por zona (A9.2).
///
/// Solo envía si la persona aceptó y tiene sesión. Como mucho una vez al
/// día (al abrir o volver a la app); al aceptar, envía en ese momento.
/// Sin internet no pasa nada: se intenta la próxima vez.
class ZoneShareProvider extends ChangeNotifier {
  static const _consentKey = 'zone_share_consent';
  static const _lastSentKey = 'zone_share_last_sent';
  static const _interval = Duration(hours: 24);

  final IExpenseRepository _expenses;
  final IZoneStatsSender _sender;
  final bool Function() _isSignedIn;
  final SharedPreferences _prefs;
  final BuildZoneTotals _build;
  final DateTime Function() _clock;

  ZoneShareProvider({
    required IExpenseRepository expenseRepository,
    required IZoneStatsSender sender,
    required bool Function() isSignedIn,
    required SharedPreferences prefs,
    BuildZoneTotals build = const BuildZoneTotals(),
    DateTime Function()? clock,
  }) : _expenses = expenseRepository,
       _sender = sender,
       _isSignedIn = isSignedIn,
       _prefs = prefs,
       _build = build,
       _clock = clock ?? DateTime.now;

  bool _sending = false;
  bool _failed = false;

  /// true si aceptó compartir; false si no (o todavía no decide).
  bool get consent => _prefs.getBool(_consentKey) ?? false;

  /// Último envío correcto; null si nunca se envió.
  DateTime? get lastSent {
    final ms = _prefs.getInt(_lastSentKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  bool get sending => _sending;

  /// true si el último intento falló (sin internet, por ejemplo).
  bool get failed => _failed;

  bool get canShare => _isSignedIn();

  Future<void> setConsent(bool value) async {
    await _prefs.setBool(_consentKey, value);
    notifyListeners();
    if (value) await syncIfDue(force: true);
  }

  /// Envía los totales si toca. Devuelve cuántas filas guardó el servidor.
  Future<int> syncIfDue({bool force = false}) async {
    if (_sending || !consent || !_isSignedIn()) return 0;
    final now = _clock();
    final last = lastSent;
    if (!force && last != null && now.difference(last) < _interval) return 0;

    _sending = true;
    _failed = false;
    notifyListeners();
    try {
      final since = BuildZoneTotals.firstDay(now);
      final movements = await _expenses.watchSince(since).first;
      final totals = _build(movements, today: now);
      final saved = totals.isEmpty ? 0 : await _sender.submit(totals);
      await _prefs.setInt(_lastSentKey, now.millisecondsSinceEpoch);
      return saved;
    } catch (_) {
      _failed = true;
      return 0;
    } finally {
      _sending = false;
      notifyListeners();
    }
  }
}
